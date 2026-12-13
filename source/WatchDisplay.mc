using Toybox.WatchUi;
using Toybox.Attention;
using Toybox.Lang;

class WatchDisplay
{
	// Layout constants (ratios of the screen height, so they scale with the device)
	const TOP_MARGIN_RATIO  = 0.03;  // margin from the top/bottom of the screen
	const GAP_RATIO         = 0.02;  // gap between two stacked widgets
	const COMPASS_RATIO     = 1.4;   // max compass diameter relative to the speed digits height
	const DIGIT_RATIO       = 0.72;  // visible height of digits relative to the font height

	// Retrieve these data from Store (https://developer.garmin.com/connect-iq/api-docs/Toybox/Application/Storage.html#getValue-instance_method)
    var climbingThreshold =  0.3;
    var sinkingThreshold  = -2.0;
	
    function initialize (dc)
    {
    }
    
    enum {VarioSink, VarioZeroing, VarioClimb}
    var varioColor = VarioZeroing; // Color of the vario display

    // Computed layout (set by layout())
    var altCenterY = 0;
    var varioCenterY = 0;
    var speedCenterY = 0;
    var speedCenterX = 0;
    var compassCX = 0;
    var compassR = 0;
    var boxLeft = 0;
    var boxRight = 0;
    var boxTop = 0;
    var boxBottom = 0;

    // Helpers based on the font sizes
    function textWidth (dc, text, font)
    {
    	var d = dc.getTextDimensions (text, font) as [ Lang.Number, Lang.Number ];
    	return d[0];
    }

    // Visible height of digits (the font height includes vertical padding)
    function digitHeight (dc, text, font)
    {
    	var d = dc.getTextDimensions (text, font) as [ Lang.Number, Lang.Number ];
    	return d[1] * DIGIT_RATIO;
    }

    // Half width of the round screen at the vertical position y
    function chordHalf (dc, y)
    {
    	var r = dc.getWidth () / 2.0;
    	var dy = y - dc.getHeight () / 2.0;
    	var v = r * r - dy * dy;
    	return v > 0 ? Math.sqrt (v) : 0;
    }

    // Stack the widgets from top to bottom using the actual text sizes:
    // speed/compass row, altitude, trend box (takes all the remaining
    // space), vario. The horizontal extents follow the round screen.
    function layout (dc, altText, varioText, speedText)
    {
    	var w = dc.getWidth ();
    	var h = dc.getHeight ();
    	var edge = h * TOP_MARGIN_RATIO;
    	var gap = h * GAP_RATIO;

    	var altH   = digitHeight (dc, altText,   Graphics.FONT_NUMBER_HOT);
    	var varioH = digitHeight (dc, varioText, Graphics.FONT_NUMBER_MILD);
    	var speedH = digitHeight (dc, speedText, Graphics.FONT_NUMBER_MILD);

    	var top = edge;
    	var bottom = h - edge;

    	// Altitude is vertically centered
    	altCenterY = h / 2.0;
    	var altTop = altCenterY - altH / 2;
    	var altBottom = altCenterY + altH / 2;

    	// Top row: uses all the space above the altitude (at least the speed height)
    	var rowH = altTop - gap - top;
    	var maxH = speedH * COMPASS_RATIO;
    	if (rowH > maxH)
    	{
    		rowH = maxH;
    	}
    	compassR = rowH / 2;
    	speedCenterY = altTop - gap - rowH / 2;
    	// Compass and speed are centered as a group: the screen center line lies in the
    	// middle: the separation equals the vertical margin
    	var speedW = textWidth (dc, speedText, Graphics.FONT_NUMBER_MILD) + textWidth (dc, " km/h", Graphics.FONT_XTINY);
    	var half = gap / 2;
    	compassCX = w / 2.0 - half - compassR;
    	speedCenterX = w / 2.0 + half + speedW / 2;
    	var rowHalfWidth = half + (speedW > compassR * 2 ? speedW : compassR * 2);

    	// Vario at the bottom
    	varioCenterY = bottom - varioH / 2;

    	// Trend box fills what is left between altitude and vario
    	boxTop = altBottom + gap;
    	boxBottom = varioCenterY - varioH / 2 - gap;
    	var boxHalf = chordHalf (dc, boxTop);
    	var halfBottom = chordHalf (dc, boxBottom);
    	if (halfBottom < boxHalf)
    	{
    		boxHalf = halfBottom;
    	}
    	boxHalf -= gap;
    	// Harmonize the width with the compass/speed row
    	if (boxHalf > rowHalfWidth)
    	{
    		boxHalf = rowHalfWidth;
    	}
    	boxLeft = w / 2 - boxHalf;
    	boxRight = w / 2 + boxHalf;
    }
    
    // Set the default color according to the vario value and clear the display
    function start (dc, vario)
    {
    	if (vario <= sinkingThreshold)
    	{
    		varioColor = VarioSink;
    	}
    	else if (vario >= climbingThreshold)
    	{
    		varioColor = VarioClimb;
    	}
    	else
    	{
    		varioColor = VarioZeroing;
    	}
     
    	// White background; the vario color is shown on the heading widget
        dc.setColor( Graphics.COLOR_WHITE, Graphics.COLOR_WHITE );
        dc.clear();
    }
    
    function end (dc)
    {
    	// NOP
    }
    
	// Display a message while waiting for the altitude
    function waitForAltitude (dc)
    {
    	dc.setColor( Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT );
    	dc.drawText (dc.getWidth () / 2, dc.getHeight() / 2, Graphics.FONT_LARGE, "starting ...", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
    
    // Heading in radians. Compass widget: a disc colored by the vario, with
    // cardinal ticks and an arrow (white outline) rotating inside it.
    function heading (dc, heading)
    {
    	var cx = compassCX;
    	var cy = speedCenterY;
    	var r = compassR;
    	
    	var color = Graphics.COLOR_LT_GRAY;
    	switch (varioColor)
    	{
    	case VarioSink:   color = Graphics.COLOR_RED; break;
    	case VarioClimb:  color = Graphics.COLOR_GREEN; break;
    	}
    	dc.setColor( color, Graphics.COLOR_TRANSPARENT );
    	dc.fillCircle (cx, cy, r);
    	dc.setColor( Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT );
    	dc.setPenWidth(2);
    	dc.drawCircle (cx, cy, r);
    	
    	// Cardinal ticks (north is longer)
    	for (var i = 0; i < 4; i++)
    	{
    		var a = i * Math.PI / 2;
    		var len = (i == 0) ? 0.28 : 0.16;
    		var dx = Math.sin(a);
    		var dy = -Math.cos(a);
    		dc.drawLine (cx + dx * r, cy + dy * r, cx + dx * r * (1 - len), cy + dy * r * (1 - len));
    	}
    	dc.setPenWidth(1);
    	
    	// Arrow pointing in the heading direction (up = north), with a notch at the back
    	var cos = Math.cos(heading);
    	var sin = Math.sin(heading);
    	var points = [[0, -0.6 * r], [-0.4 * r, 0.5 * r], [0, 0.25 * r], [0.4 * r, 0.5 * r]];
    	var pts = points.size ();
    	for (var i = 0; i < pts; i++)
    	{
    		var x0 = points[i][0];
    		var y0 = points[i][1];
    		points[i][0] = cx + x0 * cos - y0 * sin;
    		points[i][1] = cy + x0 * sin + y0 * cos;
    	}
    	dc.setColor( Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT );
    	dc.fillPolygon (points);
    	dc.setColor( Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT );
    	for (var i = 0; i < pts; i++)
    	{
    		var j = (i + 1) % pts;
    		dc.drawLine (points[i][0], points[i][1], points[j][0], points[j][1]);
    	}
    }
    	
    var blink = false;
    	
   	function altitude (dc, alt, recording)
   	{
   		var unit = " m";
   	
        var yOffset = altCenterY;
        var xOffset = dc.getWidth () / 2;
        
        var dimAlt  = dc.getTextDimensions (alt,  Graphics.FONT_NUMBER_HOT) as [ Lang.Number, Lang.Number ];
        var dimUnit = dc.getTextDimensions (unit, Graphics.FONT_XTINY) as [ Lang.Number, Lang.Number ];
        
        xOffset -= (dimAlt[0] + (recording ? 1.5: 1) * dimUnit[0]) / 2;
        
		// Display the recording indicator (red blinking circle)
        if (recording)
        {
        	if (blink)
        	{
        		dc.setColor( Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT );
        		dc.fillCircle(xOffset, yOffset, dimUnit [0] / 2);
        	}
        	blink = !blink;
        	
        	dc.setColor( Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT );
        	dc.drawCircle(xOffset, yOffset, dimUnit [0] / 2);
        	xOffset += 2 * dimUnit[0] / 3;
        }
        
        // Display the altitude
        dc.setColor( Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT );
        dc.drawText (xOffset, yOffset, Graphics.FONT_NUMBER_HOT, alt, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        
		// Display the unit of altitude
        xOffset += dimAlt[0];
        dc.setColor( Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT );
    	dc.drawText(xOffset, yOffset, Graphics.FONT_XTINY, unit, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
   	}
   	
   	function speed (dc, speed)
   	{
   		var unit = " km/h";
   	
        var yOffset = speedCenterY;
        var xOffset = speedCenterX;
        
        var dimSpeed  = dc.getTextDimensions (speed, Graphics.FONT_NUMBER_MILD) as [ Lang.Number, Lang.Number ];
        var dimUnit = dc.getTextDimensions (unit, Graphics.FONT_XTINY) as [ Lang.Number, Lang.Number ];
        
		// Display the speed
        xOffset -= (dimSpeed[0] + dimUnit[0]) / 2;
        dc.setColor( Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT );
        dc.drawText (xOffset, yOffset, Graphics.FONT_NUMBER_MILD, speed, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        
		// Display the unit of speed
        xOffset += dimSpeed[0];
        dc.setColor( Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT );
        dc.drawText (xOffset, yOffset, Graphics.FONT_XTINY, unit, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
   	}
   	
   	function beep (dc, vSpeedMS)
   	{
   		if (Attention has :playTone && $.preferences.getBeep ())
   		{
   			var freq = 600 + 75 * (vSpeedMS - climbingThreshold);
            freq = (freq < 600 ? 600: (freq > 2200 ? 2200: freq)); // clamp
   		
   			// http://blueflyvario.blogspot.com/2013/07/hardware-settings.html beep cadence
            // https://www.rpmsport.net/wordpress/wp-content/uploads/2015/01/Flymaster-VARIO-SD-manual-EN-v2.pdf  4.5.2
            // See also the matlab script beepDuration.m
            var dur = (vSpeedMS <= 0.0f ? 0.0f:  50.0f / ((vSpeedMS / 12.0f) + 0.1f));            
            dur = (dur < 75 ? 75: dur);	
            
            var toneProfile =
		    [
		        new Attention.ToneProfile( freq, dur )
		    ];
            
            Attention.playTone({:toneProfile=>toneProfile});	
		}
   	}
   	
   	function vario (dc, vario)
   	{
   		var unit = " m/s";
   	
        var yOffset = varioCenterY;
        var xOffset = dc.getWidth () / 2;

		if (varioColor == VarioClimb)
		{
			beep (dc, vario);
		}

       	var text = vario < 0 ? vario.format("%.1f"): "+" + vario.format ("%.1f");
        
        var dimVario = dc.getTextDimensions (text, Graphics.FONT_NUMBER_MILD) as [ Lang.Number, Lang.Number ];
        var dimUnit  = dc.getTextDimensions (unit, Graphics.FONT_XTINY) as [ Lang.Number, Lang.Number ];
        
		// Display the vario
       	xOffset -= (dimVario[0] + dimUnit[0]) / 2;
        dc.setColor( Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT );
        dc.drawText (xOffset, yOffset, Graphics.FONT_NUMBER_MILD, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        
		// Display the unit of vario
        xOffset += dimVario[0];
        dc.setColor( Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT );
        dc.drawText (xOffset, yOffset, Graphics.FONT_XTINY, unit, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
   	}
	
	// Full-scale range of the vario trend (m/s)
	const VARIO_FULL_SCALE = 5.0;
	
	// Trend sparkline of the last vario values, between the altitude and the vario.
	// A horizontal line marks 0 m/s; each segment is colored by the
	// instantaneous vario value (red = sink, gray = neutral, green = climb).
	function varioTrend (dc, history)
	{
		var boxMid = (boxTop + boxBottom) / 2;
		var halfH = (boxBottom - boxTop) / 2;
		
		// Visible border of the trend area
		dc.setColor( Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT );
		dc.setPenWidth(2);
		dc.drawRectangle(boxLeft, boxTop, boxRight - boxLeft, boxBottom - boxTop);
		dc.setPenWidth(1);
		
		// Horizontal reference line at 0 m/s
		dc.drawLine(boxLeft, boxMid, boxRight, boxMid);
		
		if (history == null || history.size() < 2)
		{
			return;
		}
		
		var n = history.size();
		var stepX = (boxRight - boxLeft) / (WatchData.VARIO_HISTORY_SIZE - 1);
		
		dc.setPenWidth(2);
		
		var prevX = null;
		var prevY = null;
		for (var i = 0; i < n; i++)
		{
			var v = history[i];
			var clamped = v < -VARIO_FULL_SCALE ? -VARIO_FULL_SCALE : (v > VARIO_FULL_SCALE ? VARIO_FULL_SCALE : v);
			var x = boxRight - (n - 1 - i) * stepX;
			var y = boxMid - (clamped / VARIO_FULL_SCALE) * halfH;
			if (prevX != null)
			{
				var color = Graphics.COLOR_LT_GRAY;
				if (v <= sinkingThreshold)
				{
					color = Graphics.COLOR_RED;
				}
				else if (v >= climbingThreshold)
				{
					color = Graphics.COLOR_GREEN;
				}
				dc.setColor( color, Graphics.COLOR_TRANSPARENT );
				dc.drawLine(prevX, prevY, x, y);
			}
			prevX = x;
			prevY = y;
		}
		dc.setPenWidth(1);
	}
}
