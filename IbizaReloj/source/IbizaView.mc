using Toybox.WatchUi as Ui;
using Toybox.Graphics as Gfx;
using Toybox.System as Sys;
using Toybox.Activity;
using Toybox.Math;
using Toybox.Lang;

// Pantallas: 0 Música · 1 Volumen · 2 Viaje · 3 Aparcado.  Encima de todas, el aviso de radar.
class IbizaView extends Ui.View {
    const BLUE = 0x00AAFF;
    const DIM = 0xAAAAAA;
    const PAGES = 4;
    var model;
    var page = 0;
    var ctl = false;          // «modo mando» en Música y Volumen (arriba/abajo hacen otra cosa)
    var ctlAt = 0;
    var flash = "";           // texto corto de confirmación ("Siguiente", "+"...)
    var flashAt = 0;

    function initialize(m) {
        View.initialize();
        model = m;
    }

    function onShow() { model.gps(page == 3); }
    function onHide() { model.gps(false); }

    function setPage(p) {
        page = (p + PAGES) % PAGES;
        ctl = false;
        model.gps(page == 3);
        Ui.requestUpdate();
    }

    function setCtl(on) { ctl = on; ctlAt = Sys.getTimer(); Ui.requestUpdate(); }
    function touchCtl() { ctlAt = Sys.getTimer(); }
    function say(t) { flash = t; flashAt = Sys.getTimer(); Ui.requestUpdate(); }

    function onUpdate(dc) {
        var w = dc.getWidth(), h = dc.getHeight(), cx = w / 2;
        // el modo mando se quita solo a los 10 s sin tocar nada
        if (ctl && Sys.getTimer() - ctlAt > 10000) { ctl = false; }
        dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_BLACK);
        dc.clear();

        if (model.radarOn && !model.radarHidden) { drawRadar(dc, w, h); return; }

        // aro azul (más grueso en modo mando)
        dc.setColor(ctl ? BLUE : 0x0055AA, Gfx.COLOR_TRANSPARENT);
        dc.setPenWidth(ctl ? 6 : 2);
        dc.drawCircle(cx, h / 2, cx - (ctl ? 3 : 1));
        dc.setPenWidth(1);

        // puntos de página a la derecha
        for (var i = 0; i < PAGES; i++) {
            var a = Math.toRadians(-12 + i * 8);
            var px = cx + (cx - 12) * Math.cos(a), py = h / 2 + (cx - 12) * Math.sin(a);
            dc.setColor(i == page ? Gfx.COLOR_WHITE : 0x555555, Gfx.COLOR_TRANSPARENT);
            dc.fillCircle(px.toNumber(), py.toNumber(), i == page ? 4 : 3);
        }

        if (page == 0) { drawMusic(dc, w, h); }
        else if (page == 1) { drawVolume(dc, w, h); }
        else if (page == 2) { drawTrip(dc, w, h); }
        else { drawPark(dc, w, h); }

        drawStatus(dc, w, h);

        if (flash.length() > 0 && Sys.getTimer() - flashAt < 1200) {
            dc.setColor(BLUE, Gfx.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx - 50, h - 78, 100, 36, 12);
            dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, h - 76, Gfx.FONT_SMALL, flash, Gfx.TEXT_JUSTIFY_CENTER);
        }
    }

    // arriba: título de la pantalla
    function title(dc, w, t) {
        dc.setColor(BLUE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(w / 2, 22, Gfx.FONT_XTINY, t, Gfx.TEXT_JUSTIFY_CENTER);
    }

    // abajo: conexión
    function drawStatus(dc, w, h) {
        var t = "", c = DIM;
        if (model.stale()) { t = model.sendOk ? "Abre Ibiza Mando" : "Sin móvil"; c = 0xFF5555; }
        else if (!model.conn) { t = "Móvil sin radio"; c = 0xFFAA00; }
        else { return; }
        dc.setColor(c, Gfx.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h - 40, Gfx.FONT_XTINY, t, Gfx.TEXT_JUSTIFY_CENTER);
    }

    function drawMusic(dc, w, h) {
        var cx = w / 2;
        title(dc, w, ctl ? "ARRIBA sig. / ABAJO ant." : "MÚSICA");
        var s = model.song.length() > 0 ? model.song : (model.got ? "Sin música" : "Esperando...");
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, 62, Gfx.FONT_MEDIUM, fit(dc, s, Gfx.FONT_MEDIUM, w - 50), Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, 98, Gfx.FONT_SMALL, fit(dc, model.artist, Gfx.FONT_SMALL, w - 70), Gfx.TEXT_JUSTIFY_CENTER);
        // botón grande play/pausa
        var by = h / 2 + 34, r = 34;
        dc.setColor(BLUE, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(cx, by, r);
        dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_TRANSPARENT);
        if (model.playing) {
            dc.fillRectangle(cx - 12, by - 14, 8, 28);
            dc.fillRectangle(cx + 4, by - 14, 8, 28);
        } else {
            dc.fillPolygon([[cx - 9, by - 16], [cx - 9, by + 16], [cx + 16, by]]);
        }
        // ◀◀ y ▶▶ a los lados en modo mando
        dc.setColor(ctl ? Gfx.COLOR_WHITE : 0x555555, Gfx.COLOR_TRANSPARENT);
        tri2(dc, cx + 66, by, 1);
        tri2(dc, cx - 66, by, -1);
        if (!ctl) {
            dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, by + r + 4, Gfx.FONT_XTINY, "START: play y mando", Gfx.TEXT_JUSTIFY_CENTER);
        }
    }

    // dos triángulos (siguiente / anterior)
    function tri2(dc, x, y, d) {
        for (var k = 0; k < 2; k++) {
            var o = x + d * (k * 12 - 6);
            dc.fillPolygon([[o - d * 7, y - 10], [o - d * 7, y + 10], [o + d * 7, y]]);
        }
    }

    function drawVolume(dc, w, h) {
        var cx = w / 2;
        title(dc, w, ctl ? "ARRIBA + / ABAJO -" : "VOLUMEN");
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, h / 2 - 50, Gfx.FONT_NUMBER_HOT, model.vol.toString(), Gfx.TEXT_JUSTIFY_CENTER);
        // barra
        var bw = w - 90, bx = (w - bw) / 2, by = h / 2 + 34;
        dc.setColor(0x333333, Gfx.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(bx, by, bw, 14, 7);
        var f = model.volMax > 0 ? (model.vol * bw) / model.volMax : 0;
        if (f > bw) { f = bw; }
        dc.setColor(BLUE, Gfx.COLOR_TRANSPARENT);
        if (f > 0) { dc.fillRoundedRectangle(bx, by, f, 14, 7); }
        dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, by + 22, Gfx.FONT_XTINY, ctl ? "START o ATRÁS: listo" : "de " + model.volMax + " · START: cambiar", Gfx.TEXT_JUSTIFY_CENTER);
    }

    function drawTrip(dc, w, h) {
        var cx = w / 2;
        title(dc, w, "VIAJE");
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, 46, Gfx.FONT_NUMBER_MEDIUM, model.kmh.toString(), Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, 104, Gfx.FONT_XTINY, "km/h", Gfx.TEXT_JUSTIFY_CENTER);
        var y = 132;
        if (model.tripKm10 >= 0) {
            dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, y, Gfx.FONT_MEDIUM, (model.tripKm10 / 10.0).format("%.1f") + " km · " + mins(model.tripMin), Gfx.TEXT_JUSTIFY_CENTER);
            dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, y + 34, Gfx.FONT_XTINY, "máx " + model.tripMax + " km/h", Gfx.TEXT_JUSTIFY_CENTER);
        } else {
            dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, y, Gfx.FONT_SMALL, "Sin viaje en marcha", Gfx.TEXT_JUSTIFY_CENTER);
        }
        if (model.cool != null && model.cool > -50) {
            var t = "Motor " + model.cool + "°";
            if (model.volt10 != null && model.volt10 > 0) { t += " · " + (model.volt10 / 10.0).format("%.1f") + " V"; }
            dc.setColor(model.cool > 105 ? 0xFF5555 : (model.cool < 60 ? 0x55AAFF : 0x55FF55), Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, y + 58, Gfx.FONT_XTINY, t, Gfx.TEXT_JUSTIFY_CENTER);
        }
        dc.setColor(0x555555, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, h - 62, Gfx.FONT_XTINY, "START: sincronizar", Gfx.TEXT_JUSTIFY_CENTER);
    }

    function drawPark(dc, w, h) {
        var cx = w / 2, cy = h / 2 + 10;
        title(dc, w, "APARCADO");
        if (model.parkLat == null) {
            dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, cy - 30, Gfx.FONT_SMALL, "Aún no sé\ndónde está el coche", Gfx.TEXT_JUSTIFY_CENTER);
            return;
        }
        var tc = model.toCar();
        if (tc == null) {
            dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, cy - 40, Gfx.FONT_SMALL, "Buscando GPS...", Gfx.TEXT_JUSTIFY_CENTER);
            dc.drawText(cx, cy, Gfx.FONT_XTINY, model.parkWhen, Gfx.TEXT_JUSTIFY_CENTER);
            return;
        }
        var dist = tc[0];
        // flecha hacia el coche: rumbo al coche menos hacia dónde miras
        var hd = model.myHeading;
        if (hd == null) {
            var ai = Activity.getActivityInfo();
            if (ai != null && ai.currentHeading != null) { hd = ai.currentHeading; }
        }
        if (dist < 25) {
            dc.setColor(0x55FF55, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, cy - 46, Gfx.FONT_MEDIUM, "¡Estás al lado!", Gfx.TEXT_JUSTIFY_CENTER);
        } else if (hd != null) {
            arrow(dc, cx, cy - 30, 40, tc[1] - hd);
        } else {
            dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, cy - 46, Gfx.FONT_SMALL, "Camina para ver\nla flecha", Gfx.TEXT_JUSTIFY_CENTER);
        }
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        var dt = dist >= 1000 ? (dist / 1000.0).format("%.1f") + " km" : (Math.round(dist / 5) * 5).toNumber() + " m";
        dc.drawText(cx, cy + 22, Gfx.FONT_MEDIUM, dt, Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(DIM, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + 56, Gfx.FONT_XTINY, model.parkWhen, Gfx.TEXT_JUSTIFY_CENTER);
    }

    function arrow(dc, x, y, r, ang) {
        var s = Math.sin(ang), c = Math.cos(ang);
        var pts = [[0, -r], [r * 0.55, r * 0.6], [0, r * 0.25], [-r * 0.55, r * 0.6]];
        var out = [];
        for (var i = 0; i < pts.length; i++) {
            var px = pts[i][0], py = pts[i][1];
            out.add([(x + px * c - py * s).toNumber(), (y + px * s + py * c).toNumber()]);
        }
        dc.setColor(BLUE, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(out);
    }

    function drawRadar(dc, w, h) {
        var cx = w / 2, cy = h / 2;
        dc.setColor(model.radarPassed ? 0x005500 : 0xAA0000, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, cx);
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, 30, Gfx.FONT_SMALL, model.radarPassed ? "RADAR PASADO" : "RADAR", Gfx.TEXT_JUSTIFY_CENTER);
        if (model.radarLim > 0) {
            dc.fillCircle(cx, cy - 10, 52);
            dc.setColor(0xFF0000, Gfx.COLOR_TRANSPARENT);
            dc.setPenWidth(9);
            dc.drawCircle(cx, cy - 10, 47);
            dc.setPenWidth(1);
            dc.setColor(Gfx.COLOR_BLACK, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cx, cy - 10, Gfx.FONT_NUMBER_MEDIUM, model.radarLim.toString(), Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);
        }
        dc.setColor(Gfx.COLOR_WHITE, Gfx.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + 50, Gfx.FONT_MEDIUM, model.radarDist + " m", Gfx.TEXT_JUSTIFY_CENTER);
        if (model.radarRoad.length() > 0) {
            dc.drawText(cx, cy + 84, Gfx.FONT_XTINY, fit(dc, model.radarRoad, Gfx.FONT_XTINY, w - 80), Gfx.TEXT_JUSTIFY_CENTER);
        }
    }

    function mins(m) {
        if (m < 60) { return m + " min"; }
        return (m / 60) + " h " + (m % 60).format("%02d");
    }

    // Recorta un texto con «…» para que quepa
    function fit(dc, t, font, maxW) {
        if (t == null) { return ""; }
        if (dc.getTextWidthInPixels(t, font) <= maxW) { return t; }
        var n = t.length();
        while (n > 1 && dc.getTextWidthInPixels(t.substring(0, n) + "...", font) > maxW) { n -= 1; }
        return t.substring(0, n) + "...";
    }
}
