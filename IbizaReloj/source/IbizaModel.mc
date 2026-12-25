using Toybox.WatchUi as Ui;
using Toybox.Communications as Comm;
using Toybox.Attention as Att;
using Toybox.Position as Pos;
using Toybox.Timer;
using Toybox.System as Sys;
using Toybox.Lang;
using Toybox.Math;

// Lo que se manda al móvil no necesita respuesta: solo se apunta si falla.
class IbizaComm extends Comm.ConnectionListener {
    var model;
    function initialize(m) { ConnectionListener.initialize(); model = m; }
    function onComplete() { model.sendOk = true; }
    function onError() { model.sendOk = false; Ui.requestUpdate(); }
}

// Datos de la radio (los manda Ibiza Mando) + GPS del reloj para «dónde aparqué».
class IbizaModel {
    // estado de la radio
    var got = false;          // ¿ha llegado algo del móvil?
    var lastMsg = 0;          // System.getTimer() del último mensaje
    var sendOk = true;
    var conn = false;
    var muted = false;        // radio en silencio         // ¿el móvil está conectado a la radio?
    var song = "";
    var artist = "";
    var playing = false;
    var vol = 0;
    var volMax = 15;
    var kmh = 0;
    var tripKm10 = -1;        // km del viaje × 10 (-1 = no hay viaje)
    var tripMin = 0;
    var tripMax = 0;
    var cool = null;          // temperatura del motor (OBD2)
    var volt10 = null;        // batería × 10 (OBD2)
    var rpm = null;           // revoluciones (OBD2)
    var l100 = null;          // consumo instantáneo ×10 (l/100 km)
    var lh10 = null;          // consumo parado ×10 (l/h)
    var dtcN = 0;             // averías guardadas en el motor
    var dests = [];           // destinos rápidos (nombres)
    var mant = [];            // mantenimiento: lo próximo que toca
    var alertText = "";       // aviso del motor para enseñar en grande
    var alertAt = 0;
    var warnedCool = false, warnedVolt = false, lastDtc = -1;
    var overAt = 0;           // última vibración por ir por encima del límite del radar
    var parkLat = null;
    var parkLon = null;
    var parkWhen = "";
    // radar
    var flashMsg = "";        // respuesta corta del móvil ("Guardado", "Ruta a Casa"...)
    var flashMsgAt = 0;
    var radarOn = false;
    var radarDist = 0;
    var radarLim = 0;
    var radarRoad = "";
    var radarPassed = false;
    var radarHidden = false;  // lo ha quitado con ATRÁS
    // GPS del reloj (solo en la pantalla «Aparcado»)
    var gpsOn = false;
    var myLat = null;
    var myLon = null;
    var myHeading = null;     // radianes
    var gpsQuality = 0;

    var timer;

    function initialize() { }

    function start() {
        timer = new Timer.Timer();
        timer.start(method(:tick), 5000, true);
        send("hola");
    }

    function stop() {
        if (timer != null) { timer.stop(); }
        gps(false);
    }

    // Cada 5 s: si hace rato que no llega nada, se vuelve a pedir (el móvil también lo manda solo).
    function tick() as Void {
        var ago = Sys.getTimer() - lastMsg;
        if (!got || ago > 12000) { send("hola"); }
        checkOver();
        Ui.requestUpdate();
    }

    function send(c) { sendCmd({ "c" => c }); }
    function sendVol(d) { sendCmd({ "c" => "vol", "d" => d }); }
    function sendAct(a) { sendCmd({ "c" => "act", "a" => a }); }
    function sendCmd(dict) {
        try { Comm.transmit(dict, null, new IbizaComm(self)); } catch (e) { sendOk = false; }
    }

    // Mensaje del móvil
    function onPhone(msg) {
        var d = msg.data;
        if (!(d instanceof Lang.Dictionary)) { return; }
        var t = d["t"];
        if (t != null && t.equals("r")) { onRadar(d); }
        else if (t != null && t.equals("d")) { got = true; lastMsg = Sys.getTimer(); dests = d["n"] instanceof Lang.Array ? d["n"] : []; }
        else if (t != null && t.equals("m")) { got = true; lastMsg = Sys.getTimer(); mant = d["l"] instanceof Lang.Array ? d["l"] : []; }
        else if (t != null && t.equals("f")) { got = true; lastMsg = Sys.getTimer(); flashMsg = str(d["x"]); flashMsgAt = Sys.getTimer(); }
        else { onState(d); }
        Ui.requestUpdate();
    }

    function onState(d) {
        got = true; lastMsg = Sys.getTimer(); sendOk = true;
        conn = bool(d["conn"]);
        muted = bool(d["muted"]);
        song = str(d["song"]);
        artist = str(d["art"]);
        playing = bool(d["play"]);
        vol = num(d["vol"], 0);
        volMax = num(d["volMax"], 15);
        if (volMax < 1) { volMax = 15; }
        kmh = num(d["kmh"], 0);
        tripKm10 = d["tkm"] == null ? -1 : num(d["tkm"], -1);
        tripMin = num(d["tmin"], 0);
        tripMax = num(d["tmax"], 0);
        cool = d["cool"];
        volt10 = d["volt"];
        rpm = d["rpm"]; l100 = d["l100"]; lh10 = d["lh"];
        var dn = num(d["dtcN"], 0);
        checkEngine(dn);
        if (d["plat"] != null && d["plon"] != null) {
            parkLat = d["plat"].toDouble(); parkLon = d["plon"].toDouble(); parkWhen = str(d["pwhen"]);
        }
    }

    function onRadar(d) {
        got = true; lastMsg = Sys.getTimer();
        var on = bool(d["on"]);
        if (on && !radarOn) {
            radarHidden = false;
            vibrate(true);
        } else if (on && bool(d["passed"]) && !radarPassed) {
            vibrate(false);
        }
        radarOn = on;
        radarDist = num(d["dist"], 0);
        radarLim = num(d["lim"], 0);
        radarRoad = str(d["road"]);
        radarPassed = bool(d["passed"]);
        checkOver();
    }

    // Avisos del motor en la muñeca: temperatura alta, batería baja o avería nueva
    function checkEngine(dn) {
        if (cool != null && cool > 105 && !warnedCool) { warnedCool = true; alert("¡Motor caliente! " + cool + "°"); }
        if (cool != null && cool < 100) { warnedCool = false; }
        if (volt10 != null && volt10 > 0 && volt10 < 115 && !warnedVolt) { warnedVolt = true; alert("Batería baja " + (volt10 / 10.0).format("%.1f") + " V"); }
        if (volt10 != null && volt10 >= 122) { warnedVolt = false; }
        if (lastDtc >= 0 && dn > lastDtc) { alert("Avería nueva en el motor"); }
        lastDtc = dn; dtcN = dn;
    }
    function alert(t) { alertText = t; alertAt = Sys.getTimer(); vibrate(true); }

    // Radar: si vas por encima del límite, vibra fuerte cada 4 s hasta que bajes o lo pases
    function checkOver() {
        if (radarOn && !radarPassed && radarLim > 0 && kmh > radarLim + 2 && Sys.getTimer() - overAt > 4000) {
            overAt = Sys.getTimer();
            if (Att has :vibrate) { try { Att.vibrate([new Att.VibeProfile(100, 600), new Att.VibeProfile(0, 150), new Att.VibeProfile(100, 600)]); } catch (e) { } }
            if (Att has :playTone) { try { Att.playTone(Att.TONE_ALARM); } catch (e) { } }
        }
    }

    function vibrate(strong) {
        if (!(Att has :vibrate)) { return; }
        try {
            if (strong) {
                Att.vibrate([new Att.VibeProfile(100, 400), new Att.VibeProfile(0, 200), new Att.VibeProfile(100, 400)]);
                if (Att has :playTone) { Att.playTone(Att.TONE_ALERT_HI); }
            } else {
                Att.vibrate([new Att.VibeProfile(50, 200)]);
            }
        } catch (e) { }
    }

    // ---- GPS del reloj ----
    function gps(on) {
        if (on == gpsOn) { return; }
        gpsOn = on;
        try {
            if (on) { Pos.enableLocationEvents(Pos.LOCATION_CONTINUOUS, method(:onPos)); }
            else { Pos.enableLocationEvents(Pos.LOCATION_DISABLE, method(:onPos)); }
        } catch (e) { gpsOn = false; }
    }

    function onPos(info as Pos.Info) as Void {
        if (info == null || info.position == null) { return; }
        var r = info.position.toDegrees();
        myLat = r[0].toDouble(); myLon = r[1].toDouble();
        gpsQuality = info.accuracy == null ? 0 : info.accuracy;
        if (info.heading != null && info.speed != null && info.speed > 1.0) { myHeading = info.heading; }
        Ui.requestUpdate();
    }

    // Distancia (m) y rumbo (radianes, 0 = norte) del reloj al coche
    function toCar() {
        if (myLat == null || parkLat == null) { return null; }
        var la1 = Math.toRadians(myLat), la2 = Math.toRadians(parkLat);
        var dla = la2 - la1, dlo = Math.toRadians(parkLon - myLon);
        var a = Math.sin(dla / 2) * Math.sin(dla / 2) + Math.cos(la1) * Math.cos(la2) * Math.sin(dlo / 2) * Math.sin(dlo / 2);
        var dist = 6371000.0 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
        var y = Math.sin(dlo) * Math.cos(la2);
        var x = Math.cos(la1) * Math.sin(la2) - Math.sin(la1) * Math.cos(la2) * Math.cos(dlo);
        return [dist, Math.atan2(y, x)];
    }

    // ---- ayudas ----
    function bool(v) { return v != null && (v instanceof Lang.Boolean) && v; }
    function str(v) { return v == null ? "" : v.toString(); }
    function num(v, def) {
        if (v == null) { return def; }
        if (v instanceof Lang.Number) { return v; }
        try { return v.toNumber(); } catch (e) { return def; }
    }
    function stale() { return !got || Sys.getTimer() - lastMsg > 30000; }
}
