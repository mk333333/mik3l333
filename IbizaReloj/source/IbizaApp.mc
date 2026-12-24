using Toybox.Application as App;
using Toybox.WatchUi as Ui;
using Toybox.Communications as Comm;

// App «Ibiza» del reloj: arranca, escucha al móvil (Ibiza Mando) y enseña la pantalla.
class IbizaApp extends App.AppBase {
    var model;

    function initialize() {
        AppBase.initialize();
        model = new IbizaModel();
    }

    function onStart(state) {
        Comm.registerForPhoneAppMessages(model.method(:onPhone));
        model.start();
    }

    function onStop(state) {
        model.stop();
    }

    function getInitialView() {
        var view = new IbizaView(model);
        return [view, new IbizaDelegate(model, view)];
    }
}
