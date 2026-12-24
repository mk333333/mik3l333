using Toybox.WatchUi as Ui;
using Toybox.System as Sys;
using Toybox.Timer;
using Toybox.Attention as Att;

// Botones del fēnix (pulsación corta):
//   ARRIBA / ABAJO  → cambiar de pantalla (Música, Volumen, Viaje, Aparcado)
//   START           → en Música: play/pausa y «modo mando» (ARRIBA siguiente, ABAJO anterior)
//                     en Volumen: «modo mando» (ARRIBA +, ABAJO -)
//                     en Viaje: sincronizar · en Aparcado: volver a buscar el GPS
//   ATRÁS           → salir del modo mando / quitar el aviso de radar / salir de la app
// Pulsación larga (más de medio segundo):
//   ARRIBA → carpeta siguiente · ABAJO → carpeta anterior · START → silencio (mute)
class IbizaDelegate extends Ui.BehaviorDelegate {
    var model;
    var view;

    function initialize(m, v) {
        BehaviorDelegate.initialize();
        model = m;
        view = v;
    }

    var downAt = {};          // cuándo se apretó cada botón
    var longDone = {};        // ya se hizo la acción larga (no hacer también la corta)
    var longTimer = null;
    var longKey = null;

    // Se mira la pulsación larga con un temporizador: a los 650 ms hace la acción sin esperar a soltar
    function onKeyPressed(evt) {
        var k = evt.getKey();
        if (k != Ui.KEY_UP && k != Ui.KEY_DOWN && k != Ui.KEY_ENTER) { return false; }
        downAt[k] = Sys.getTimer(); longDone[k] = false; longKey = k;
        if (longTimer == null) { longTimer = new Timer.Timer(); }
        longTimer.stop();
        longTimer.start(method(:onLong), 650, false);
        return true;
    }

    function onKeyReleased(evt) {
        var k = evt.getKey();
        if (longTimer != null && longKey == k) { longTimer.stop(); }
        if (k != Ui.KEY_UP && k != Ui.KEY_DOWN && k != Ui.KEY_ENTER) { return false; }
        if (longDone[k] == true) { longDone[k] = false; return true; }
        return false;
    }

    function onLong() {
        var k = longKey;
        if (k == null || radarShown()) { return; }
        longDone[k] = true;
        if (k == Ui.KEY_UP) { model.sendAct("nextFolder"); view.say("Carpeta >"); }
        else if (k == Ui.KEY_DOWN) { model.sendAct("prevFolder"); view.say("< Carpeta"); }
        else { model.sendAct("mute"); view.say("Silencio"); }
        if (Att has :vibrate) { try { Att.vibrate([new Att.VibeProfile(40, 80)]); } catch (e) { } }
    }

    function onKey(evt) {
        var k = evt.getKey();
        if (longDone[k] == true) { return true; }     // ya hizo la acción larga
        if (k == Ui.KEY_UP) { return up(); }
        if (k == Ui.KEY_DOWN) { return down(); }
        if (k == Ui.KEY_ENTER) { return enter(); }
        if (k == Ui.KEY_ESC) { return back(); }
        return false;
    }

    // Algunos relojes mandan también estas (no hacen nada más: ya se ha gestionado en onKey)
    function onNextPage() { return true; }
    function onPreviousPage() { return true; }
    function onSelect() { return true; }
    function onBack() { return back(); }

    function up() {
        if (radarShown()) { return true; }
        if (view.ctl && view.page == 0) { model.send("next"); view.touchCtl(); view.say("Siguiente"); return true; }
        if (view.ctl && view.page == 1) { model.sendVol(1); localVol(1); view.touchCtl(); view.say("+"); return true; }
        view.setPage(view.page - 1);
        return true;
    }

    function down() {
        if (radarShown()) { return true; }
        if (view.ctl && view.page == 0) { model.send("prev"); view.touchCtl(); view.say("Anterior"); return true; }
        if (view.ctl && view.page == 1) { model.sendVol(-1); localVol(-1); view.touchCtl(); view.say("-"); return true; }
        view.setPage(view.page + 1);
        return true;
    }

    function enter() {
        if (radarShown()) { model.radarHidden = true; Ui.requestUpdate(); return true; }
        if (view.page == 0) {
            model.send("play");
            model.playing = !model.playing;           // se ve al instante; el móvil confirma después
            view.setCtl(true);
            return true;
        }
        if (view.page == 1) { view.setCtl(!view.ctl); return true; }
        if (view.page == 2) { openTripMenu(); return true; }
        if (view.page == 3) { model.send("sync"); view.say("Sincronizando"); return true; }
        if (view.page == 4) { openParkMenu(); return true; }
        if (view.page == 5) { openDests(); return true; }
        model.send("mant"); view.say("Actualizando");
        return true;
    }

    function back() {
        if (radarShown()) { model.radarHidden = true; Ui.requestUpdate(); return true; }
        if (view.ctl) { view.setCtl(false); return true; }
        return false;                                  // sale de la app
    }

    // Viaje → START: que la radio diga la hora o el viaje en voz alta
    function openTripMenu() {
        var m = new Ui.Menu2({ :title => "Que diga la radio" });
        m.addItem(new Ui.MenuItem("La hora", null, "time", {}));
        m.addItem(new Ui.MenuItem("El viaje", "km y tiempo", "trip", {}));
        m.addItem(new Ui.MenuItem("Sincronizar", null, "sync", {}));
        Ui.pushView(m, new IbizaPick(model, view, "say"), Ui.SLIDE_UP);
    }

    // Aparcado → START: guardar aquí con el GPS del reloj, o volver a buscar el GPS
    function openParkMenu() {
        var m = new Ui.Menu2({ :title => "Aparcado" });
        m.addItem(new Ui.MenuItem("Aparcado aquí", "con el GPS del reloj", "here", {}));
        m.addItem(new Ui.MenuItem("Buscar GPS", null, "gps", {}));
        Ui.pushView(m, new IbizaPick(model, view, "park"), Ui.SLIDE_UP);
    }

    // Destinos → START: lista; al elegir, la radio abre el navegador con ese destino
    function openDests() {
        var n = model.dests.size();
        if (n == 0) { model.send("dests"); view.say("Pidiendo"); return; }
        var m = new Ui.Menu2({ :title => "Ir a..." });
        for (var i = 0; i < n; i++) { m.addItem(new Ui.MenuItem(model.dests[i].toString(), null, i, {})); }
        Ui.pushView(m, new IbizaPick(model, view, "dest"), Ui.SLIDE_UP);
    }

    function radarShown() { return model.radarOn && !model.radarHidden; }

    function localVol(d) {
        var v = model.vol + d;
        if (v < 0) { v = 0; }
        if (v > model.volMax) { v = model.volMax; }
        model.vol = v;
    }
}

// Lo que se elige en los menús
class IbizaPick extends Ui.Menu2InputDelegate {
    var model, view, kind;
    function initialize(m, v, k) { Menu2InputDelegate.initialize(); model = m; view = v; kind = k; }
    function onSelect(item) {
        var id = item.getId();
        Ui.popView(Ui.SLIDE_DOWN);
        if (kind.equals("dest")) { model.sendCmd({ "c" => "dest", "i" => id }); view.say("Ruta..."); return; }
        if (kind.equals("say")) {
            if (id.equals("sync")) { model.send("sync"); view.say("Sincronizando"); }
            else { model.sendAct(id); view.say("Hablando"); }
            return;
        }
        if (id.equals("here")) {
            if (model.myLat == null) { view.say("Sin GPS aún"); model.gps(true); return; }
            model.sendCmd({ "c" => "park", "lat" => model.myLat, "lon" => model.myLon });
            model.parkLat = model.myLat; model.parkLon = model.myLon; model.parkWhen = "ahora";
            view.say("Guardado");
        } else { model.gps(false); model.gps(true); view.say("GPS"); }
    }
}
