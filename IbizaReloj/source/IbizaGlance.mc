using Toybox.Application as App;
using Toybox.Application.Storage as St;
using Toybox.Background as Bg;
using Toybox.System as Sys;
using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;
using Toybox.Lang;

// Lo último que se sabe de la radio, para la vista rápida (canción, volumen, si suena)
(:background :glance)
module IbizaStore {
    function save(d) {
        try {
            if (d["song"] != null) { St.setValue("g_song", d["song"].toString()); }
            if (d["art"] != null) { St.setValue("g_art", d["art"].toString()); }
            if (d["play"] != null) { St.setValue("g_play", d["play"] == true); }
            if (d["vol"] != null) { St.setValue("g_vol", d["vol"]); }
            St.setValue("g_at", Sys.getTimer());
        } catch (e) { }
    }
}

// Servicio en segundo plano: el móvil manda el estado y se apunta (aunque la app esté cerrada)
(:background)
class IbizaBg extends Sys.ServiceDelegate {
    function initialize() { ServiceDelegate.initialize(); }
    function onPhoneAppMessage(msg) {
        var d = msg.data;
        if (d instanceof Lang.Dictionary && d["t"] != null && d["t"].equals("s")) {
            Bg.exit({ "song" => d["song"], "art" => d["art"], "play" => d["play"], "vol" => d["vol"] });
        } else { Bg.exit(null); }
    }
}

// Vista rápida en el carrusel de widgets
(:glance)
class IbizaGlance extends Ui.GlanceView {
    function initialize() { GlanceView.initialize(); }
    function onUpdate(dc) {
        var s = St.getValue("g_song"), a = St.getValue("g_art"), p = St.getValue("g_play"), v = St.getValue("g_vol");
        var h = dc.getHeight();
        dc.setColor(0x00AAFF, Gfx.COLOR_TRANSPARENT);
        dc.drawText(0, 0, Gfx.FONT_XTINY, "IBIZA" + (v != null ? "  ·  vol " + v : ""), Gfx.TEXT_JUSTIFY_LEFT);
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        var t = (s == null || s.toString().length() == 0) ? "Abre para manejar la música" : ((p == true ? "> " : "|| ") + s);
        dc.drawText(0, h / 2 - 2, Gfx.FONT_XTINY, t, Gfx.TEXT_JUSTIFY_LEFT);
        if (a != null && a.toString().length() > 0) {
            dc.setColor(0xAAAAAA, Gfx.COLOR_TRANSPARENT);
            dc.drawText(0, h - 22, Gfx.FONT_XTINY, a, Gfx.TEXT_JUSTIFY_LEFT);
        }
    }
}
