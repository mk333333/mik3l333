using Toybox.Application as App;
using Toybox.WatchUi as Ui;
using Toybox.Communications as Comm;
using Toybox.Background as Bg;
using Toybox.System as Sys;
using Toybox.Lang;

// App «Ibiza» del reloj (widget): en el carrusel enseña la canción (vista rápida);
// al abrirla, maneja Ibiza Mando y la radio. Con la app cerrada, un servicio en segundo
// plano apunta lo último que manda el móvil para que la vista rápida esté al día.
(:background :glance)
class IbizaApp extends App.AppBase {
    var model;

    function initialize() { AppBase.initialize(); }

    function onStart(state) { }

    function onStop(state) { if (model != null) { model.stop(); } }

    function getInitialView() {
        model = new IbizaModel();
        Comm.registerForPhoneAppMessages(model.method(:onPhone));
        try { if (Bg has :registerForPhoneAppMessageEvent) { Bg.registerForPhoneAppMessageEvent(); } } catch (e) { }
        model.start();
        var view = new IbizaView(model);
        return [view, new IbizaDelegate(model, view)];
    }

    (:glance)
    function getGlanceView() { return [new IbizaGlance()]; }

    function getServiceDelegate() { return [new IbizaBg()]; }

    // lo que apuntó el servicio en segundo plano
    function onBackgroundData(data) {
        if (data instanceof Lang.Dictionary) { IbizaStore.save(data); }
        Ui.requestUpdate();
    }
}
