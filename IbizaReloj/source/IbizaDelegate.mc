using Toybox.WatchUi as Ui;

// Botones del fēnix:
//   ARRIBA / ABAJO  → cambiar de pantalla (Música, Volumen, Viaje, Aparcado)
//   START           → en Música: play/pausa y «modo mando» (ARRIBA siguiente, ABAJO anterior)
//                     en Volumen: «modo mando» (ARRIBA +, ABAJO -)
//                     en Viaje: sincronizar · en Aparcado: volver a buscar el GPS
//   ATRÁS           → salir del modo mando / quitar el aviso de radar / salir de la app
class IbizaDelegate extends Ui.BehaviorDelegate {
    var model;
    var view;

    function initialize(m, v) {
        BehaviorDelegate.initialize();
        model = m;
        view = v;
    }

    function onKey(evt) {
        var k = evt.getKey();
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
        if (view.page == 2) { model.send("sync"); view.say("Sincronizando"); return true; }
        model.gps(false); model.gps(true); view.say("GPS");
        return true;
    }

    function back() {
        if (radarShown()) { model.radarHidden = true; Ui.requestUpdate(); return true; }
        if (view.ctl) { view.setCtl(false); return true; }
        return false;                                  // sale de la app
    }

    function radarShown() { return model.radarOn && !model.radarHidden; }

    function localVol(d) {
        var v = model.vol + d;
        if (v < 0) { v = 0; }
        if (v > model.volMax) { v = model.volMax; }
        model.vol = v;
    }
}
