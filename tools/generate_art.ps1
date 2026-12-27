Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$artRoot = Join-Path $projectRoot 'art'
New-Item -ItemType Directory -Path $artRoot -Force | Out-Null

function Get-PixelColor {
	param(
		[string]$Hex,
		[int]$Alpha = 255
	)
	$value = $Hex.TrimStart('#')
	return [System.Drawing.Color]::FromArgb(
		$Alpha,
		[Convert]::ToInt32($value.Substring(0, 2), 16),
		[Convert]::ToInt32($value.Substring(2, 2), 16),
		[Convert]::ToInt32($value.Substring(4, 2), 16)
	)
}

function New-PixelCanvas {
	param([int]$Width, [int]$Height)
	$bitmap = [System.Drawing.Bitmap]::new(
		$Width,
		$Height,
		[System.Drawing.Imaging.PixelFormat]::Format32bppArgb
	)
	$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
	$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::None
	$graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::None
	$graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
	$graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver
	return [pscustomobject]@{ Bitmap = $bitmap; Graphics = $graphics }
}

function Fill-PixelRect {
	param(
		[System.Drawing.Graphics]$Graphics,
		[string]$Hex,
		[int]$X, [int]$Y, [int]$Width, [int]$Height,
		[int]$Alpha = 255
	)
	$brush = [System.Drawing.SolidBrush]::new((Get-PixelColor $Hex $Alpha))
	try { $Graphics.FillRectangle($brush, $X, $Y, $Width, $Height) }
	finally { $brush.Dispose() }
}

function Fill-PixelEllipse {
	param(
		[System.Drawing.Graphics]$Graphics,
		[string]$Hex,
		[int]$X, [int]$Y, [int]$Width, [int]$Height,
		[int]$Alpha = 255
	)
	$brush = [System.Drawing.SolidBrush]::new((Get-PixelColor $Hex $Alpha))
	try { $Graphics.FillEllipse($brush, $X, $Y, $Width, $Height) }
	finally { $brush.Dispose() }
}

function Draw-PixelLine {
	param(
		[System.Drawing.Graphics]$Graphics,
		[string]$Hex,
		[int]$X1, [int]$Y1, [int]$X2, [int]$Y2,
		[int]$Width = 1,
		[int]$Alpha = 255
	)
	$pen = [System.Drawing.Pen]::new((Get-PixelColor $Hex $Alpha), [single]$Width)
	try { $Graphics.DrawLine($pen, $X1, $Y1, $X2, $Y2) }
	finally { $pen.Dispose() }
}

function Fill-PixelPoly {
	param(
		[System.Drawing.Graphics]$Graphics,
		[string]$Hex,
		[object[]]$Points,
		[int]$Alpha = 255
	)
	$nativePoints = [System.Drawing.Point[]]@(
		foreach ($point in $Points) {
			[System.Drawing.Point]::new([int]$point[0], [int]$point[1])
		}
	)
	$brush = [System.Drawing.SolidBrush]::new((Get-PixelColor $Hex $Alpha))
	try { $Graphics.FillPolygon($brush, $nativePoints) }
	finally { $brush.Dispose() }
}

function Draw-PixelPoly {
	param(
		[System.Drawing.Graphics]$Graphics,
		[string]$Hex,
		[object[]]$Points,
		[int]$Width = 1
	)
	$nativePoints = [System.Drawing.Point[]]@(
		foreach ($point in $Points) {
			[System.Drawing.Point]::new([int]$point[0], [int]$point[1])
		}
	)
	$pen = [System.Drawing.Pen]::new((Get-PixelColor $Hex), [single]$Width)
	try { $Graphics.DrawPolygon($pen, $nativePoints) }
	finally { $pen.Dispose() }
}

function Save-PixelCanvas {
	param($Canvas, [string]$Path)
	$Canvas.Graphics.Dispose()
	$Canvas.Bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
	$Canvas.Bitmap.Dispose()
}

function Draw-Hero {
	param([System.Drawing.Graphics]$Graphics, [int]$X, [int]$Y, [int]$Pose)

	$group = [int][math]::Floor($Pose / 6)
	$phase = $Pose % 6
	$bobOffsets = @(0, -1, -1, 0, 0, -1)
	$walkOffsets = @(-2, -1, 0, 2, 1, 0)
	$bob = 0
	$leftStep = 0
	$bodyLean = 0
	if ($group -eq 0) { $bob = $bobOffsets[$phase] }
	if ($group -eq 1) {
		$bob = $bobOffsets[$phase]
		$leftStep = $walkOffsets[$phase]
	}
	if ($group -eq 2) {
		$attackSteps = @(-1, -2, -2, -1, 0, 0)
		$attackLeans = @(0, 1, 2, 3, 2, 1)
		$leftStep = $attackSteps[$phase]
		$bodyLean = $attackLeans[$phase]
	}
	if ($group -eq 3) {
		if ($phase -eq 0) { $bob = -2 }
		if ($phase -eq 1) { $bob = 1 }
		if ($phase -eq 2 -or $phase -eq 3) { $bob = 2 }
	}
	$leftLegX = 8 + $leftStep
	$rightLegX = 18 - $leftStep
	$leftLegTopX = $leftLegX + 6
	$leftLegToeX = $leftLegX + 7
	$leftLegInnerX = $leftLegX + 2
	$leftLegHeelX = $leftLegX - 2
	$leftBootX = $leftLegX - 2
	$rightLegTopX = $rightLegX + 5
	$rightLegToeX = $rightLegX + 6
	$rightLegInnerX = $rightLegX + 3
	$rightLegHeelX = $rightLegX - 1
	$rightBootX = $rightLegX - 1
	$Graphics.TranslateTransform([single]($X + $bodyLean), [single]($Y + $bob))
	Fill-PixelEllipse $Graphics '#080B10' 4 44 24 3 170
	$capeColor = '#4C252B'
	if ($group -eq 4) { $capeColor = '#633038' }
	if ($group -eq 3 -and ($phase -eq 2 -or $phase -eq 3)) {
		Fill-PixelPoly $Graphics $capeColor @(
			@(10, 18), @(20, 18), @(31, 29), @(30, 35), @(18, 34), @(5, 31)
		)
	} else {
		Fill-PixelPoly $Graphics $capeColor @(
			@(10, 15), @(21, 14), @(26, 29), @(28, 41), @(19, 40), @(7, 37), @(6, 26)
		)
	}
	Fill-PixelPoly $Graphics '#25272A' @(
		@($leftLegX, 36), @($leftLegTopX, 35), @($leftLegToeX, 44),
		@($leftLegInnerX, 46), @($leftLegHeelX, 43)
	)
	Fill-PixelPoly $Graphics '#323437' @(
		@($rightLegX, 35), @($rightLegTopX, 35), @($rightLegToeX, 43),
		@($rightLegInnerX, 46), @($rightLegHeelX, 43)
	)
	Fill-PixelRect $Graphics '#17191B' $leftBootX 43 8 3
	Fill-PixelRect $Graphics '#17191B' $rightBootX 43 9 3
	Fill-PixelPoly $Graphics '#44484A' @(
		@(10, 19), @(21, 18), @(24, 32), @(21, 37), @(9, 36), @(7, 29)
	)
	Fill-PixelRect $Graphics '#78613E' 8 27 16 3
	Fill-PixelRect $Graphics '#A78249' 14 26 4 4
	Fill-PixelPoly $Graphics '#24272A' @(
		@(10, 13), @(13, 7), @(20, 5), @(25, 10), @(24, 21), @(19, 24), @(11, 21)
	)
	Fill-PixelPoly $Graphics '#6D3439' @(
		@(9, 14), @(12, 6), @(19, 3), @(25, 9), @(23, 13), @(16, 10), @(10, 17)
	)
	Fill-PixelRect $Graphics '#D3B374' 19 14 3 2
	Fill-PixelRect $Graphics '#14181B' 18 18 5 3
	Fill-PixelRect $Graphics '#AAB6AA' 12 19 8 2
	Fill-PixelRect $Graphics '#777A72' 8 23 4 10

	switch ($group) {
		0 {
			Draw-PixelLine $Graphics '#B5B8AC' 23 29 29 37 2
			Draw-PixelLine $Graphics '#987746' 22 28 25 31 2
		}
		1 {
			$handY = 26 + ($phase % 2)
			Draw-PixelLine $Graphics '#B5B8AC' 22 $handY 29 (32 - ($phase % 2)) 2
			Draw-PixelLine $Graphics '#987746' 21 $handY 24 ($handY + 3) 2
		}
		2 {
			switch ($phase) {
				0 { Draw-PixelLine $Graphics '#B5B8AC' 22 25 27 14 2; Draw-PixelLine $Graphics '#987746' 20 24 24 28 2 }
				1 { Draw-PixelLine $Graphics '#B5B8AC' 22 21 29 7 2; Draw-PixelLine $Graphics '#987746' 20 22 24 27 2 }
				2 { Draw-PixelLine $Graphics '#B5B8AC' 23 18 30 5 2; Draw-PixelLine $Graphics '#987746' 20 20 25 25 2 }
				3 {
					Fill-PixelRect $Graphics '#B6B8AE' 23 20 9 2
					Fill-PixelRect $Graphics '#D1D2C3' 28 18 4 2
					Fill-PixelRect $Graphics '#F0D9A0' 30 20 2 1
				}
				4 { Draw-PixelLine $Graphics '#B5B8AC' 21 22 29 34 2; Draw-PixelLine $Graphics '#987746' 19 22 23 27 2 }
				5 { Draw-PixelLine $Graphics '#B5B8AC' 21 24 29 37 2; Draw-PixelLine $Graphics '#987746' 19 23 23 28 2 }
			}
		}
		3 {
			switch ($phase) {
				0 { Draw-PixelLine $Graphics '#B5B8AC' 22 26 29 9 2 }
				1 { Draw-PixelLine $Graphics '#B5B8AC' 22 28 29 40 2 }
				2 { Draw-PixelLine $Graphics '#B5B8AC' 21 25 30 23 2 }
				3 { Draw-PixelLine $Graphics '#B5B8AC' 19 22 29 15 2 }
				4 { Draw-PixelLine $Graphics '#B5B8AC' 23 13 24 38 3 }
				5 { Draw-PixelLine $Graphics '#B5B8AC' 22 16 24 39 3 }
			}
			Draw-PixelLine $Graphics '#987746' 20 23 23 27 2
		}
		4 {
			Draw-PixelLine $Graphics '#B5B8AC' 21 27 29 37 2
			if ($phase -eq 0 -or $phase -eq 1) {
				Fill-PixelRect $Graphics '#D4674E' 7 25 3 3
				Fill-PixelRect $Graphics '#D4674E' 24 20 3 3
			}
			if ($phase -ge 2) {
				Fill-PixelPoly $Graphics '#25272A' @(
					@(2, 39), @(28, 39), @(31, 45), @(4, 46)
				)
			}
		}
		5 {
			$raise = $phase * 0
			if ($phase -lt 3) {
				Draw-PixelLine $Graphics '#B5B8AC' 22 (25 - $phase) 29 (15 - $phase) 2
				Draw-PixelLine $Graphics '#987746' 20 (24 - $phase) 24 (28 - $phase) 2
			} else {
				Draw-PixelLine $Graphics '#B5B8AC' 22 24 31 10 2
				Fill-PixelRect $Graphics '#D1B06B' 25 11 5 3
				Fill-PixelRect $Graphics '#F0D9A0' 27 9 2 2
			}
		}
	}
	$Graphics.ResetTransform()
}

function Draw-WardenBlade {
	param([System.Drawing.Graphics]$Graphics, [int]$Group, [int]$Phase)
	$x1 = 28
	$y1 = 26
	$x2 = 58
	$y2 = 60
	switch ($Group) {
		2 {
			$x1 = 27
			$y1 = 24
			switch ($Phase) {
				0 { $x2 = 49; $y2 = 22 }
				1 { $x2 = 53; $y2 = 13 }
				2 { $x2 = 56; $y2 = 7 }
				3 { $x2 = 58; $y2 = 4 }
			}
		}
		3 {
			switch ($Phase) {
				0 { $x1 = 26; $y1 = 28; $x2 = 50; $y2 = 56 }
				1 { $x1 = 27; $y1 = 29; $x2 = 57; $y2 = 60 }
				2 { $x1 = 28; $y1 = 30; $x2 = 62; $y2 = 58 }
				3 { $x1 = 29; $y1 = 30; $x2 = 58; $y2 = 58 }
			}
		}
		4 {
			$x1 = 25
			$y1 = 29
			$x2 = 54
			$y2 = 20 + $Phase
		}
		5 {
			switch ($Phase) {
				0 { $x1 = 24; $y1 = 29; $x2 = 58; $y2 = 36 }
				1 { $x1 = 23; $y1 = 30; $x2 = 62; $y2 = 36 }
				2 { $x1 = 22; $y1 = 31; $x2 = 64; $y2 = 35 }
				3 { $x1 = 24; $y1 = 30; $x2 = 58; $y2 = 34 }
			}
		}
		6 {
			$x1 = 26
			$y1 = 27
			$x2 = 62
			$y2 = 24
		}
		7 {
			$x1 = 24
			$y1 = 29
			$x2 = 64
			$y2 = 28
		}
		8 {
			$x2 = 56
			$y2 = 48 + ($Phase % 2) * 3
		}
	}
	Draw-PixelLine $Graphics '#202529' $x1 $y1 $x2 $y2 9
	Draw-PixelLine $Graphics '#A9ADA7' ($x1 + 1) ($y1 - 1) ($x2 - 1) ($y2 - 1) 6
	Draw-PixelLine $Graphics '#E0DFD0' ($x1 + 2) ($y1 - 2) ($x2 - 3) ($y2 - 2) 2
	Fill-PixelPoly $Graphics '#75582F' @(
		@([int]($x1 - 5), [int]($y1 - 4)), @([int]($x1 + 4), [int]($y1 - 2)),
		@([int]($x1 + 6), [int]($y1 + 6)), @([int]($x1 - 3), [int]($y1 + 7))
	)
	Draw-PixelLine $Graphics '#272522' $x1 $y1 ($x1 + 4) ($y1 + 4) 3
	Fill-PixelRect $Graphics '#C2A463' ($x1 - 4) ($y1 - 2) 5 5
	Fill-PixelRect $Graphics '#E0C17B' ($x1 - 2) ($y1) 3 2
}


function Draw-Warden {
	param([System.Drawing.Graphics]$Graphics, [int]$X, [int]$Y, [int]$Pose)

	$group = [int][math]::Floor($Pose / 4)
	$phase = $Pose % 4
	if ($group -eq 9) {
		$Graphics.TranslateTransform([single]$X, [single]$Y)
		$fade = 255 - $phase * 28
		Fill-PixelEllipse $Graphics '#080B10' 4 57 40 5 170
		Fill-PixelPoly $Graphics '#111418' @(
			@(2, 45), @(10, 37), @(23, 39), @(43, 45), @(46, 54), @(38, 59), @(9, 57), @(3, 52)
		) $fade
		Fill-PixelPoly $Graphics '#3A3B39' @(
			@(9, 43), @(17, 36), @(30, 40), @(37, 47), @(32, 53), @(11, 52), @(6, 49)
		) $fade
		Fill-PixelPoly $Graphics '#222629' @(
			@(6, 34), @(12, 28), @(22, 29), @(27, 35), @(24, 43), @(13, 44), @(8, 40)
		) $fade
		Fill-PixelRect $Graphics '#512A27' 14 35 6 2 $fade
		Draw-PixelLine $Graphics '#202529' 27 53 58 60 9
		Draw-PixelLine $Graphics '#A9ADA7' 28 52 57 59 6
		Draw-PixelLine $Graphics '#E0DFD0' 30 51 54 57 2
		$Graphics.ResetTransform()
		return
	}

	$bob = 0
	$step = 0
	$idleBobs = @(0, -1, -1, 0)
	$walkBobs = @(0, -1, 0, -1)
	$walkSteps = @(-2, 0, 2, 0)
	if ($group -eq 0) { $bob = $idleBobs[$phase] }
	if ($group -eq 1) {
		$bob = $walkBobs[$phase]
		$step = $walkSteps[$phase]
	}
	if ($group -eq 3 -or $group -eq 5 -or $group -eq 7) {
		$step = @(-2, 0, 2, 1)[$phase]
	}
	$commitOffset = 0
	switch ($group) {
		2 { $commitOffset = @(-8, -12, -14, -10)[$phase] }
		3 { $commitOffset = @(10, 14, 18, 12)[$phase] }
		4 { $commitOffset = @(-6, -12, -16, -10)[$phase] }
		5 { $commitOffset = @(8, 13, 17, 11)[$phase] }
		6 { $commitOffset = @(-4, -8, -12, -7)[$phase] }
		7 { $commitOffset = @(10, 15, 20, 12)[$phase] }
		8 { $commitOffset = @(8, 4, -4, -8)[$phase] }
	}
	$step = $step + $commitOffset / 3
	$Graphics.TranslateTransform([single]$X, [single]($Y + $bob))
	Fill-PixelEllipse $Graphics '#080B10' 4 57 40 5 190
	Fill-PixelPoly $Graphics '#17191B' @(
		@(13, 13), @(29, 12), @(38, 29), @(42, 50), @(35, 55), @(6, 55), @(2, 49), @(7, 28)
	)
	Fill-PixelPoly $Graphics '#3A3B39' @(
		@(9, 22), @(34, 20), @(40, 40), @(34, 49), @(7, 49), @(3, 39)
	)
	Fill-PixelPoly $Graphics '#56574F' @(
		@(7, 22), @(13, 18), @(20, 20), @(21, 29), @(14, 33), @(6, 29)
	)
	Fill-PixelPoly $Graphics '#56574F' @(
		@(28, 19), @(37, 20), @(43, 28), @(39, 33), @(29, 30)
	)
	Fill-PixelPoly $Graphics '#817255' @(
		@(7, 21), @(2, 15), @(11, 18), @(16, 23)
	)
	Fill-PixelPoly $Graphics '#817255' @(
		@(31, 22), @(42, 17), @(40, 25), @(35, 28)
	)
	Fill-PixelPoly $Graphics '#6D6048' @(
		@(10, 24), @(18, 22), @(25, 25), @(29, 38), @(21, 45), @(9, 40), @(6, 32)
	)
	Fill-PixelPoly $Graphics '#99917A' @(
		@(12, 25), @(19, 24), @(24, 27), @(26, 36), @(20, 41), @(12, 37), @(10, 31)
	)
	Fill-PixelPoly $Graphics '#35393A' @(
		@(15, 27), @(21, 26), @(23, 35), @(19, 39), @(13, 36)
	)
	Fill-PixelRect $Graphics '#8F6838' 17 30 3 8
	Fill-PixelRect $Graphics '#D1B06B' 16 32 5 4
	Fill-PixelPoly $Graphics '#222629' @(
		@(10, 14), @(11, 5), @(20, 1), @(30, 5), @(32, 16), @(27, 23), @(14, 23)
	)
	Fill-PixelPoly $Graphics '#817255' @(
		@(12, 8), @(5, 1), @(17, 5), @(19, 13)
	)
	Fill-PixelPoly $Graphics '#817255' @(
		@(25, 11), @(35, 4), @(33, 16), @(29, 21)
	)
	Fill-PixelRect $Graphics '#A33932' 15 14 13 2
	Fill-PixelRect $Graphics '#E0764A' 17 14 9 1

	$handX = 28
	$handY = 26
	$elbowX = 34
	$elbowY = 29
	switch ($group) {
		2 {
			$handX = 27; $handY = 24; $elbowX = 34; $elbowY = 28
		}
		3 {
			switch ($Phase) {
				0 { $handX = 26; $handY = 28; $elbowX = 34; $elbowY = 26 }
				1 { $handX = 27; $handY = 29; $elbowX = 35; $elbowY = 27 }
				2 { $handX = 28; $handY = 30; $elbowX = 36; $elbowY = 28 }
				3 { $handX = 29; $handY = 30; $elbowX = 36; $elbowY = 27 }
			}
		}
		4 {
			$handX = 25; $handY = 29; $elbowX = 34; $elbowY = 21
		}
		5 {
			switch ($Phase) {
				0 { $handX = 24; $handY = 29; $elbowX = 34; $elbowY = 24 }
				1 { $handX = 23; $handY = 30; $elbowX = 34; $elbowY = 24 }
				2 { $handX = 22; $handY = 31; $elbowX = 35; $elbowY = 25 }
				3 { $handX = 24; $handY = 30; $elbowX = 34; $elbowY = 24 }
			}
		}
		6 {
			$handX = 26; $handY = 27; $elbowX = 35; $elbowY = 23
		}
		7 {
			$handX = 24; $handY = 29; $elbowX = 34; $elbowY = 25
		}
		8 {
			$handX = 27; $handY = 29; $elbowX = 34; $elbowY = 25
		}
	}
	Draw-PixelLine $Graphics '#303433' 29 27 $elbowX $elbowY 6
	Draw-PixelLine $Graphics '#777A71' 31 26 $elbowX ($elbowY - 1) 5
	Fill-PixelEllipse $Graphics '#B5A47A' ($handX - 4) ($handY - 4) 9 9
	Fill-PixelRect $Graphics '#4A4B43' ($handX - 3) ($handY - 2) 7 5

	$handX = 28
	$handY = 26
	$elbowX = 34
	$elbowY = 29
	switch ($group) {
		2 {
			$handX = 27
			$handY = 24
			$elbowX = 34
			$elbowY = 28
		}
		3 {
			switch ($Phase) {
				0 { $handX = 27; $handY = 29; $elbowX = 34; $elbowY = 26 }
				1 { $handX = 28; $handY = 29; $elbowX = 35; $elbowY = 27 }
				2 { $handX = 29; $handY = 30; $elbowX = 36; $elbowY = 28 }
				3 { $handX = 29; $handY = 29; $elbowX = 36; $elbowY = 27 }
			}
		}
		4 {
			$handX = 27
			$handY = 26
			$elbowX = 35
			$elbowY = 21
		}
		5 {
			switch ($Phase) {
				0 { $handX = 25; $handY = 29; $elbowX = 34; $elbowY = 24 }
				1 { $handX = 24; $handY = 30; $elbowX = 34; $elbowY = 24 }
				2 { $handX = 24; $handY = 31; $elbowX = 35; $elbowY = 25 }
				3 { $handX = 25; $handY = 30; $elbowX = 34; $elbowY = 24 }
			}
		}
		6 {
			$handX = 28
			$handY = 27
			$elbowX = 34
			$elbowY = 23
		}
		7 {
			$handX = 27
			$handY = 29
			$elbowX = 35
			$elbowY = 25
		}
		8 {
			$handX = 27
			$handY = 29
			$elbowX = 34
			$elbowY = 25
		}
	}
	Draw-PixelLine $Graphics '#303433' 29 27 $elbowX $elbowY 6
	Draw-PixelLine $Graphics '#777A71' 31 26 $elbowX ($elbowY - 1) 5
	Fill-PixelEllipse $Graphics '#B5A47A' ($handX - 4) ($handY - 4) 9 9
	Fill-PixelRect $Graphics '#4A4B43' ($handX - 3) ($handY - 2) 7 5


	$leftLegX = 10 + $step
	$rightLegX = 24 - $step
	Fill-PixelPoly $Graphics '#282A2A' @(
		@($leftLegX, 47), @(($leftLegX + 8), 46), @(($leftLegX + 9), 56), @(($leftLegX + 1), 58)
	)
	Fill-PixelPoly $Graphics '#282A2A' @(
		@($rightLegX, 46), @(($rightLegX + 9), 47), @(($rightLegX + 10), 56), @(($rightLegX + 1), 58)
	)
	Draw-PixelLine $Graphics '#726346' ($leftLegX + 1) 50 ($leftLegX + 7) 50 2
	Draw-PixelLine $Graphics '#726346' ($rightLegX + 1) 50 ($rightLegX + 8) 50 2
	if ($group -eq 2 -or $group -eq 4 -or $group -eq 5 -or $group -eq 6 -or $group -eq 7) {
		Draw-PixelLine $Graphics '#9B9C8E' 7 21 17 20 3
		Draw-PixelLine $Graphics '#5A5E59' 31 20 40 24 3
		Draw-PixelLine $Graphics '#343937' 10 33 31 33 2
	}
	Draw-WardenBlade $Graphics $group $phase
	$Graphics.ResetTransform()
}

if ($false) {
if ($false) {
$intro = New-PixelCanvas 1280 720
$ig = $intro.Graphics
Fill-PixelRect $ig '#050910' 0 0 1280 720

# Layered moonlit clouds, kept painterly rather than circular.
Fill-PixelPoly $ig '#101827' @(
	@(0, 145), @(70, 118), @(155, 126), @(232, 92), @(318, 118),
	@(402, 76), @(515, 112), @(598, 84), @(685, 119), @(788, 74),
	@(892, 112), @(1005, 88), @(1120, 122), @(1280, 102),
	@(1280, 222), @(0, 222)
)
Fill-PixelPoly $ig '#182231' @(
	@(0, 174), @(108, 142), @(198, 168), @(302, 132), @(408, 166),
	@(530, 128), @(640, 164), @(756, 136), @(872, 170), @(1020, 130),
	@(1140, 158), @(1280, 142), @(1280, 250), @(0, 250)
)
Fill-PixelPoly $ig '#26313E' @(
	@(0, 220), @(115, 188), @(215, 214), @(342, 176), @(472, 208),
	@(610, 166), @(720, 202), @(860, 174), @(980, 212), @(1128, 188),
	@(1280, 218), @(1280, 278), @(0, 278)
)

Fill-PixelEllipse $ig '#98A59E' 808 58 118 118
Fill-PixelEllipse $ig '#CBD3B9' 826 76 82 82
Fill-PixelRect $ig '#CBD3B9' 830 112 16 4
Fill-PixelRect $ig '#CBD3B9' 876 96 8 6
Fill-PixelRect $ig '#CBD3B9' 846 138 6 4

# Far mountain silhouettes.
Fill-PixelPoly $ig '#111824' @(
	@(0, 438), @(82, 390), @(170, 410), @(278, 352), @(390, 398),
	@(510, 310), @(650, 394), @(760, 328), @(884, 390), @(1015, 316),
	@(1140, 378), @(1280, 324), @(1280, 656), @(0, 656)
)
Fill-PixelPoly $ig '#1A222D' @(
	@(0, 500), @(120, 438), @(260, 478), @(410, 404), @(570, 466),
	@(720, 382), @(860, 444), @(1000, 376), @(1140, 438), @(1280, 382),
	@(1280, 656), @(0, 656)
)

# A high, rocky hill with a strong single apex.
Fill-PixelPoly $ig '#262A2D' @(
	@(0, 656), @(0, 535), @(145, 506), @(270, 468), @(405, 424),
	@(535, 378), @(650, 322), @(760, 272), @(866, 218),
	@(970, 260), @(1088, 330), @(1280, 438), @(1280, 656)
)
Fill-PixelPoly $ig '#333A3A' @(
	@(70, 656), @(190, 532), @(320, 485), @(445, 438),
	@(560, 390), @(680, 338), @(790, 284), @(866, 238),
	@(942, 282), @(1058, 356), @(1160, 430), @(1280, 470),
	@(1280, 656)
)
Fill-PixelPoly $ig '#303535' @(
	@(150, 656), @(300, 536), @(430, 486), @(556, 436),
	@(665, 386), @(790, 326), @(866, 278), @(930, 304),
	@(1034, 384), @(1128, 456), @(1280, 510), @(1280, 656)
)

# Castle keep, side towers and crenellations.
$castleX = 866
$castleTop = 220
Fill-PixelRect $ig '#1A1C1D' ($castleX - 180) 300 360 180
Fill-PixelRect $ig '#242829' ($castleX - 112) 220 224 260
Fill-PixelPoly $ig '#303433' @(
	@([int]($castleX - 112), 220), @([int]($castleX - 82), 190), @([int]($castleX - 42), 220),
	@([int]($castleX - 42), 480), @([int]($castleX - 112), 480)
)
Fill-PixelPoly $ig '#303433' @(
	@([int]($castleX + 42), 220), @([int]($castleX + 82), 190), @([int]($castleX + 112), 220),
	@([int]($castleX + 112), 480), @([int]($castleX + 42), 480)
)
Fill-PixelRect $ig '#17191A' ($castleX - 52) 280 104 200
Draw-PixelLine $ig '#77786E' ($castleX - 52) 280 ($castleX - 52) 480 3
Draw-PixelLine $ig '#77786E' ($castleX + 52) 280 ($castleX + 52) 480 3

# Side towers.
foreach ($tower in @(710, 1022)) {
	Fill-PixelRect $ig '#1D2020' ($tower - 42) 300 84 180
	Fill-PixelRect $ig '#303433' ($tower - 34) 286 68 194
	for ($cx = $tower - 30; $cx -le $tower + 24; $cx += 18) {
		Fill-PixelRect $ig '#17191A' $cx 302 10 16
	}
	Fill-PixelRect $ig '#151718' ($tower - 48) 276 96 12
	for ($cx = $tower - 42; $cx -le $tower + 30; $cx += 18) {
		Fill-PixelRect $ig '#252827' $cx 264 12 12
	}
	Draw-PixelLine $ig '#6C6D63' ($tower - 34) 316 ($tower - 34) 474 2
	Draw-PixelLine $ig '#6C6D63' ($tower + 34) 316 ($tower + 34) 474 2
}

# Central gothic gate and bell tower.
Fill-PixelRect $ig '#101213' ($castleX - 38) 382 76 98
Fill-PixelEllipse $ig '#101213' ($castleX - 38) 352 76 76
Fill-PixelRect $ig '#3A3831' ($castleX - 46) 316 92 18
Fill-PixelRect $ig '#232625' ($castleX - 36) 262 72 54
Fill-PixelPoly $ig '#202322' @(
	@([int]($castleX - 36), 262), @([int]$castleX, 188), @([int]($castleX + 36), 262)
)
Fill-PixelRect $ig '#151718' ($castleX - 8) 218 16 44
Fill-PixelRect $ig '#B69A5D' ($castleX - 4) 228 8 22

for ($x = $castleX - 94; $x -le $castleX + 94; $x += 24) {
	Draw-PixelLine $ig '#565950' $x 332 $x 480 1
}
for ($y = 318; $y -le 470; $y += 22) {
	Draw-PixelLine $ig '#3F433F' ($castleX - 112) $y ($castleX + 112) $y 1
}

# Switchback road, outlined and lit at the switchbacks.
Draw-PixelLine $ig '#171819' 40 648 220 610 34
Draw-PixelLine $ig '#171819' 220 610 290 570 34
Draw-PixelLine $ig '#171819' 290 570 430 530 34
Draw-PixelLine $ig '#171819' 430 530 520 490 34
Draw-PixelLine $ig '#171819' 520 490 610 450 34
Draw-PixelLine $ig '#171819' 610 450 555 408 34
Draw-PixelLine $ig '#171819' 555 408 690 362 34
Draw-PixelLine $ig '#171819' 690 362 790 318 34
Draw-PixelLine $ig '#171819' 790 318 750 278 34
Draw-PixelLine $ig '#171819' 750 278 866 230 34

Draw-PixelLine $ig '#77705B' 40 648 220 610 20
Draw-PixelLine $ig '#77705B' 220 610 290 570 20
Draw-PixelLine $ig '#77705B' 290 570 430 530 20
Draw-PixelLine $ig '#77705B' 430 530 520 490 20
Draw-PixelLine $ig '#77705B' 520 490 610 450 20
Draw-PixelLine $ig '#77705B' 610 450 555 408 20
Draw-PixelLine $ig '#77705B' 555 408 690 362 20
Draw-PixelLine $ig '#77705B' 690 362 790 318 20
Draw-PixelLine $ig '#77705B' 790 318 750 278 20
Draw-PixelLine $ig '#77705B' 750 278 866 230 20

foreach ($torch in @(@(220,610), @(430,530), @(555,408), @(790,318), @(866,230))) {
	Fill-PixelRect $ig '#4A3825' $torch[0] ($torch[1] - 16) 5 16
	Fill-PixelEllipse $ig '#C5A765' ($torch[0] - 4) ($torch[1] - 22) 13 13
	Fill-PixelEllipse $ig '#E0C37A' ($torch[0]) ($torch[1] - 20) 5 6
}

# Valley fog and rain haze.
for ($fy = 0; $fy -lt 5; $fy++) {
	$fyPos = 520 + $fy * 16
	Fill-PixelRect $ig '#809090' 0 $fyPos 1280 9 18
	Fill-PixelEllipse $ig '#95A09A' (80 + $fy * 170) ($fyPos - 18) 260 62 28
	Fill-PixelEllipse $ig '#99A49E' (520 + $fy * 130) ($fyPos - 14) 300 48 22
}

# Lighting and texture highlights.
for ($sx = 12; $sx -lt 1280; $sx += 47) {
	Fill-PixelRect $ig '#738081' $sx 610 2 2 30
}
for ($y = 260; $y -lt 620; $y += 38) {
	Fill-PixelRect $ig '#9AA1A0' (870 + (($y / 38) % 3) * 18) $y 3 2 55
}

Save-PixelCanvas $intro (Join-Path $artRoot 'intro_castle.png')
}
}

$castleOnly = New-PixelCanvas 1280 720
$cg = $castleOnly.Graphics
Fill-PixelPoly $cg '#111927' @(
	@(320,720),(320,560),(390,520),(460,560),(520,500),(590,540),
	@(650,480),(720,520),(790,440),(860,500),(940,540),(1020,600),(1280,720)
)
Fill-PixelRect $cg '#1A1C1D' 520 300 360 220
Fill-PixelRect $cg '#242829' 590 230 220 290
Fill-PixelPoly $cg '#303433' @(
	@(590,230),(620,190),(650,230),(650,520),(590,520)
)
Fill-PixelPoly $cg '#303433' @(
	@(750,230),(780,190),(810,230),(810,520),(750,520)
)
Fill-PixelRect $cg '#17191A' 660 300 80 220
Fill-PixelRect $cg '#101213' 670 390 60 130
Fill-PixelEllipse $cg '#101213' 670 360 60 60
Fill-PixelPoly $cg '#202322' @(
	@(660,300),(700,220),(740,300)
)
foreach ($tx in @(520,620,720,820,920)) {
	Fill-PixelRect $cg '#171A1A' ($tx - 32) 300 64 220
	Fill-PixelRect $cg '#252827' ($tx - 38) 250 76 50
	for ($wx = $tx - 22; $wx -le $tx + 14; $wx += 18) {
		Fill-PixelRect $cg '#090B0B' $wx 360 10 18
	}
}
for ($y = 330; $y -le 500; $y += 24) {
	Draw-PixelLine $cg '#565950' 520 $y 920 $y 1
}
Fill-PixelRect $cg '#151718' 680 210 40 90
Fill-PixelRect $cg '#B69A5D' 692 220 16 36
Save-PixelCanvas $castleOnly (Join-Path $artRoot 'castle_only.png')

if ($false) {
if ($false) {
# Ten standalone castle studies. They are deliberately background-only assets:
# no roads, weather, rain, player, Warden, text, or HUD are baked into them.
for ($castleIndex = 1; $castleIndex -le 10; $castleIndex++) {
	$study = New-PixelCanvas 1280 720
	$sg = $study.Graphics
	Fill-PixelRect $sg '#060B13' 0 0 1280 720

	$moonX = @(890, 760, 950, 210, 830, 520, 720, 950, 760, 930)[$castleIndex - 1]
	$moonY = @(86, 112, 72, 96, 56, 88, 68, 92, 70, 62)[$castleIndex - 1]
	Fill-PixelEllipse $sg '#7F918A' ($moonX - 66) ($moonY - 66) 132 132
	Fill-PixelEllipse $sg '#BCC5AE' ($moonX - 44) ($moonY - 44) 88 88

	for ($cloud = 0; $cloud -lt 6; $cloud++) {
		$cloudX = -180 + $cloud * 250
		$cloudY = 118 + ($cloud % 3) * 26
		Fill-PixelEllipse $sg '#111A28' ($cloudX - 70) ($cloudY - 18) 170 48
		Fill-PixelEllipse $sg '#182433' ($cloudX - 24) ($cloudY - 34) 126 64
	}

	Fill-PixelPoly $sg '#101722' @(
		@(0,430), @(120,380), @(240,402), @(360,346), @(480,390),
		@(610,318), @(740,388), @(880,330), @(1020,400), @(1160,350),
		@(1280,390), @(1280,720), @(0,720)
	)
	Fill-PixelPoly $sg '#1A222B' @(
		@(0,520),(150,454),(300,488),(450,420),(600,474),
		@(760,402),(910,462),(1060,400),(1280,480),(1280,720),(0,720)
	)

	$cx = 790
	$baseY = 510
	switch ($castleIndex) {
		1 {
			Fill-PixelPoly $sg '#202528' @(
				@(390,640),(430,520),(560,470),(690,430),(790,330),
				@(895,430),(1008,475),(1135,540),(1280,610),(1280,720),(300,720)
			)
			Fill-PixelRect $sg '#151918' 610 260 360 250
			Fill-PixelRect $sg '#252927' 680 210 220 300
			foreach ($tx in @(610,790,970)) {
				Fill-PixelRect $sg '#171A1A' ($tx - 44) 220 88 290
				Fill-PixelPoly $sg '#303433' @(
					@([int]($tx - 44),220),@([int]$tx,150),@([int]($tx + 44),220),
					@([int]($tx + 44),510),@([int]($tx - 44),510)
				)
			}
			Fill-PixelRect $sg '#0B0D0D' 780 390 40 120
		}
		2 {
			Fill-PixelPoly $sg '#242A2A' @(
				@(220,640),(350,520),(500,480),(650,420),(800,330),
				@(930,430),(1080,490),(1280,560),(1280,720),(220,720)
			)
			Fill-PixelRect $sg '#1A1E1E' 620 300 340 220
			foreach ($tx in @(630,760,890)) {
				Fill-PixelRect $sg '#202424' ($tx - 38) 250 76 270
				Fill-PixelPoly $sg '#343938' @(
					@([int]($tx - 38),250),@([int]$tx,190),@([int]($tx + 38),250),
					@([int]($tx + 38),520),@([int]($tx - 38),520)
				)
			}
			Fill-PixelRect $sg '#0A0C0C' 760 400 46 120
		}
		3 {
			Fill-PixelPoly $sg '#202522' @(
				@(380,650),(520,520),(650,460),(790,360),(915,470),
				@(1060,530),(1280,590),(1280,720),(380,720)
			)
			Fill-PixelRect $sg '#151918' 720 190 230 330
			Fill-PixelRect $sg '#252927' 760 140 150 380
			foreach ($tx in @(720,835,950)) {
				Fill-PixelRect $sg '#171A1A' ($tx - 34) 260 68 260
				Fill-PixelPoly $sg '#343939' @(
					@([int]($tx - 34),260),@([int]$tx,200),@([int]($tx + 34),260),
					@([int]($tx + 34),520),@([int]($tx - 34),520)
				)
			}
			Fill-PixelRect $sg '#090B0B' 785 390 50 130
		}
		4 {
			Fill-PixelPoly $sg '#1B2022' @(
				@(420,650),(520,560),(620,510),(760,470),(880,430),
				@(1040,500),(1280,610),(1280,720),(420,720)
			)
			Fill-PixelRect $sg '#171A1A' 720 300 260 220
			Fill-PixelRect $sg '#242827' 760 230 180 290
			Fill-PixelRect $sg '#101313' 800 180 120 340
			foreach ($tx in @(720,840,960)) {
				Fill-PixelRect $sg '#1C201F' ($tx - 26) 280 52 240
			}
			Fill-PixelRect $sg '#090B0B' 810 390 54 130
		}
		5 {
			Fill-PixelPoly $sg '#272A27' @(
				@(340,650),(470,540),(600,500),(730,430),(850,350),
				@(960,450),(1100,520),(1280,600),(1280,720),(340,720)
			)
			Fill-PixelRect $sg '#1A1D1C' 610 320 330 200
			Fill-PixelRect $sg '#242825' 680 260 190 260
			foreach ($tx in @(610,760,910)) {
				Fill-PixelRect $sg '#171A19' ($tx - 38) 270 76 250
			}
			Fill-PixelRect $sg '#0A0C0C' 770 390 48 130
		}
		6 {
			Fill-PixelPoly $sg '#242A2B' @(
				@(360,650),(470,530),(620,460),(760,390),(900,450),
				@(1040,520),(1280,610),(1280,720),(360,720)
			)
			Fill-PixelRect $sg '#202524' 660 270 280 250
			Fill-PixelPoly $sg '#303433' @(
				@(660,270),(710,210),(760,270),(760,520),(660,520)
			)
			Fill-PixelPoly $sg '#303433' @(
				@(840,270),(890,210),(940,270),(940,520),(840,520)
			)
			Fill-PixelRect $sg '#0C0E0E' 770 385 52 135
		}
		7 {
			Fill-PixelPoly $sg '#1D2222' @(
				@(300,650),(430,540),(560,480),(680,410),(820,360),
				@(930,440),(1060,500),(1280,590),(1280,720),(300,720)
			)
			Fill-PixelRect $sg '#171A1A' 650 260 300 260
			Fill-PixelRect $sg '#252927' 700 205 200 315
			Fill-PixelRect $sg '#0D1010' 750 380 60 140
		}
		8 {
			Fill-PixelPoly $sg '#252928' @(
				@(420,650),(530,530),(670,470),(800,400),(930,470),
				@(1060,530),(1280,610),(1280,720),(420,720)
			)
			Fill-PixelRect $sg '#1A1D1C' 660 280 300 240
			Fill-PixelRect $sg '#242826' 720 210 180 310
			foreach ($tx in @(680,800,920)) {
				Fill-PixelRect $sg '#171918' ($tx - 32) 250 64 270
			}
			Fill-PixelRect $sg '#0A0C0C' 770 390 48 130
		}
		9 {
			Fill-PixelPoly $sg '#1D2221' @(
				@(360,650),(500,530),(620,480),(760,410),(880,470),
				@(1020,520),(1280,590),(1280,720),(360,720)
			)
			Fill-PixelRect $sg '#171A19' 630 290 360 230
			foreach ($tx in @(650,760,870,980)) {
				Fill-PixelRect $sg '#202322' ($tx - 36) 230 72 290
			}
			Fill-PixelRect $sg '#0A0C0C' 785 390 48 130
		}
		10 {
			Fill-PixelPoly $sg '#202628' @(
				@(300,650),(450,530),(590,470),(730,390),(860,450),
				@(1000,510),(1280,600),(1280,720),(300,720)
			)
			Fill-PixelRect $sg '#171A1A' 650 260 300 260
			Fill-PixelRect $sg '#252927' 700 200 200 320
			Fill-PixelRect $sg '#0C0E0E' 770 390 60 130
			for ($tx = 650; $tx -le 950; $tx += 60) {
				Fill-PixelRect $sg '#171918' $tx 245 18 275
			}
		}
	}

	# Small stone windows and gate details, varied per style.
	for ($wx = 640; $wx -le 940; $wx += 36) {
		Fill-PixelRect $sg '#090B0B' $wx 330 12 24
	}

	$studyName = 'intro_castle_{0:D2}.png' -f $castleIndex
	Save-PixelCanvas $study (Join-Path $artRoot $studyName)
}
# Extra cinematic candidates for selection. These remain static PNG compositions.
$candidateA = New-PixelCanvas 1280 720
$ca = $candidateA.Graphics
Fill-PixelRect $ca '#080F1A' 0 0 1280 720
Fill-PixelEllipse $ca '#C8CDB2' 900 70 118 118
Fill-PixelPoly $ca '#111827' @(
	@(0, 190), @(140, 150), @(310, 176), @(470, 132), @(620, 176),
	@(780, 140), @(930, 180), @(1120, 146), @(1280, 172), @(1280, 280), @(0, 280)
)
Fill-PixelPoly $ca '#141D26' @(
	@(0, 520), @(180, 430), @(350, 470), @(520, 360), @(680, 420),
	@(830, 330), @(980, 402), @(1120, 360), @(1280, 420), @(1280, 720), @(0, 720)
)
Fill-PixelRect $ca '#23282A' 720 280 360 200
Fill-PixelRect $ca '#151817' 790 220 220 260
Fill-PixelPoly $ca '#303433' @(
	@(790,220),(790,188),(820,188),(820,220),(870,220),
	@(870,188),(900,188),(900,220),(960,220),(960,188),(990,188),(990,220)
)
Fill-PixelRect $ca '#0D1010' 885 355 40 125
Fill-PixelEllipse $ca '#0D1010' 885 330 40 50
Fill-PixelPoly $ca '#15191A' @(
	@(720,480),(650,520),(575,560),(490,600),(390,620),(250,660),(70,680),(70,720),(1280,720),(1280,520),(1080,480)
)
Draw-PixelLine $ca '#1A1C1A' 70 680 250 620 42
Draw-PixelLine $ca '#77705B' 70 680 250 620 22
Draw-PixelLine $ca '#77705B' 250 620 430 560 22
Draw-PixelLine $ca '#77705B' 430 560 580 510 22
Draw-PixelLine $ca '#77705B' 580 510 700 460 22
Draw-PixelLine $ca '#77705B' 700 460 790 420 22
Draw-PixelLine $ca '#77705B' 790 420 840 390 22
Draw-PixelLine $ca '#77705B' 840 390 900 350 22
Save-PixelCanvas $candidateA (Join-Path $artRoot 'intro_candidate_a.png')

$candidateB = New-PixelCanvas 1280 720
$cb = $candidateB.Graphics
Fill-PixelRect $cb '#090E18' 0 0 1280 720
Fill-PixelEllipse $cb '#D0D5BF' 620 62 150 150
Fill-PixelPoly $cb '#111925' @(
	@(0, 220), @(160, 188), @(320, 220), @(480, 176), @(640, 216),
	@(800, 172), @(960, 210), @(1120, 180), @(1280, 218), @(1280, 300), @(0, 300)
)
Fill-PixelPoly $cb '#2A3034' @(
	@(0,720),(0,520),(180,490),(330,430),(470,450),(610,390),
	@(750,430),(880,360),(1020,400),(1280,310),(1280,720)
)
Fill-PixelRect $cb '#111416' 690 310 210 240
Fill-PixelRect $cb '#252927' 715 260 160 290
Fill-PixelRect $cb '#151817' 745 220 100 330
Fill-PixelPoly $cb '#303433' @(
	@(745,220),(795,168),(845,220),(845,550),(745,550)
)
Fill-PixelRect $cb '#0D0F0F' 770 390 50 160
Fill-PixelEllipse $cb '#0D0F0F' 770 360 50 60
for ($x = 755; $x -le 835; $x += 24) {
	Fill-PixelRect $cb '#17191A' $x 300 10 16
}
Draw-PixelLine $cb '#171819' 40 680 180 620 34
Draw-PixelLine $cb '#77705B' 40 680 180 620 20
Draw-PixelLine $cb '#77705B' 180 620 320 570 20
Draw-PixelLine $cb '#77705B' 320 570 470 510 20
Draw-PixelLine $cb '#77705B' 470 510 610 440 20
Draw-PixelLine $cb '#77705B' 610 440 720 385 20
Draw-PixelLine $cb '#77705B' 720 385 795 390 20
Save-PixelCanvas $candidateB (Join-Path $artRoot 'intro_candidate_b.png')

$candidateC = New-PixelCanvas 1280 720
$cc = $candidateC.Graphics
Fill-PixelRect $cc '#060B14' 0 0 1280 720
Fill-PixelEllipse $cc '#B7C1AC' 160 70 132 132
Fill-PixelPoly $cc '#101824' @(
	@(0, 200), @(180, 150), @(340, 190), @(520, 138), @(700, 188),
	@(860, 150), @(1040, 196), @(1280, 154), @(1280, 300), @(0, 300)
)
Fill-PixelPoly $cc '#252B2E' @(
	@(0,720),(0,520),(150,480),(300,430),(430,460),(550,390),
	@(680,420),(820,350),(970,390),(1120,320),(1280,380),(1280,720)
)
Fill-PixelRect $cc '#141616' 980 220 180 300
Fill-PixelRect $cc '#242827' 1010 180 120 340
Fill-PixelRect $cc '#101212' 1040 145 60 375
Fill-PixelPoly $cc '#303433' @(
	@(1040,145),(1070,90),(1100,145),(1100,520),(1040,520)
)
Fill-PixelRect $cc '#0B0C0C' 1052 365 36 155
Fill-PixelEllipse $cc '#0B0C0C' 1052 342 36 46
Draw-PixelLine $cc '#77705B' 60 650 210 610 18
Draw-PixelLine $cc '#77705B' 210 610 340 565 18
Draw-PixelLine $cc '#77705B' 340 565 470 520 18
Draw-PixelLine $cc '#77705B' 470 520 600 470 18
Draw-PixelLine $cc '#77705B' 600 470 730 420 18
Draw-PixelLine $cc '#77705B' 730 420 860 375 18
Draw-PixelLine $cc '#77705B' 860 375 970 320 18
Draw-PixelLine $cc '#77705B' 970 320 1070 270 18
Save-PixelCanvas $candidateC (Join-Path $artRoot 'intro_candidate_c.png')

$castleIntro = New-PixelCanvas 1280 720
$ci = $castleIntro.Graphics
Fill-PixelRect $ci '#070B12' 0 0 1280 720

# Storm sky bands.
Fill-PixelPoly $ci '#0B1320' @(
	@(0, 0), @(1280, 0), @(1280, 190),
	@(1080, 158), @(900, 178), @(740, 140), @(540, 176),
	@(340, 132), @(180, 166), @(0, 128)
)
Fill-PixelPoly $ci '#101927' @(
	@(0, 110), @(128, 86), @(250, 108), @(384, 74),
	@(510, 112), @(660, 82), @(810, 116), @(960, 78),
	@(1100, 112), @(1280, 88), @(1280, 220), @(0, 220)
)
Fill-PixelPoly $ci '#182332' @(
	@(0, 168), @(140, 142), @(285, 168), @(430, 128),
	@(585, 166), @(735, 132), @(900, 174), @(1045, 136),
	@(1160, 168), @(1280, 148), @(1280, 260), @(0, 260)
)

# A pale moon only partially visible through the storm.
Fill-PixelEllipse $ci '#788A86' 900 46 98 98
Fill-PixelEllipse $ci '#AAB6A5' 920 66 58 58

# Distant mountain chain.
Fill-PixelPoly $ci '#101620' @(
	@(0, 430), @(100, 362), @(210, 404), @(330, 338),
	@(455, 398), @(580, 320), @(710, 402), @(830, 338),
	@(955, 400), @(1080, 322), @(1180, 390), @(1280, 342),
	@(1280, 656), @(0, 656)
)
Fill-PixelPoly $ci '#151C25' @(
	@(0, 500), @(130, 428), @(270, 474), @(420, 390),
	@(570, 460), @(725, 376), @(860, 448), @(1020, 370),
	@(1140, 430), @(1280, 384), @(1280, 656), @(0, 656)
)

# Massive cliff, not a generic triangle.
Fill-PixelPoly $ci '#20262A' @(
	@(0, 656), @(0, 548), @(120, 510), @(220, 492),
	@(330, 450), @(455, 402), @(575, 352), @(690, 300),
	@(790, 242), @(895, 190), @(1010, 238),
	@(1125, 326), @(1280, 430), @(1280, 656)
)
Fill-PixelPoly $ci '#2C3232' @(
	@(165, 656), @(250, 528), @(360, 474), @(480, 426),
	@(590, 380), @(690, 330), @(790, 272), @(895, 220),
	@(988, 270), @(1090, 350), @(1180, 430), @(1280, 488),
	@(1280, 656)
)
Fill-PixelPoly $ci '#343937' @(
	@(300, 656), @(390, 532), @(510, 472), @(620, 420),
	@(720, 366), @(805, 316), @(895, 260), @(960, 290),
	@(1050, 372), @(1140, 444), @(1280, 520), @(1280, 656)
)

# Castle silhouette built from a keep and uneven towers.
Fill-PixelRect $ci '#111414' 676 206 244 260
Fill-PixelRect $ci '#171A1A' 704 168 188 298
Fill-PixelRect $ci '#242725' 754 132 88 334
Fill-PixelPoly $ci '#171A1A' @(
	@(754,132), @(798,74), @(842,132), @(842,466), @(754,466)
)
Fill-PixelRect $ci '#111313' 636 256 98 210
Fill-PixelRect $ci '#171919' 882 248 102 218
Fill-PixelRect $ci '#101212' 620 238 130 20
Fill-PixelRect $ci '#101212' 864 230 136 20

# Battlements.
for ($x = 708; $x -le 884; $x += 44) {
	Fill-PixelRect $ci '#1A1C1C' $x 152 24 28
}
for ($x = 646; $x -le 712; $x += 22) {
	Fill-PixelRect $ci '#1A1C1C' $x 246 14 18
}
for ($x = 888; $x -le 966; $x += 22) {
	Fill-PixelRect $ci '#1A1C1C' $x 238 14 18
}

# Central gate and distant light.
Fill-PixelRect $ci '#080A0A' 766 350 64 116
Fill-PixelEllipse $ci '#080A0A' 766 320 64 64
Fill-PixelRect $ci '#26251E' 780 364 36 102
Fill-PixelRect $ci '#B29A5E' 794 376 8 28
Fill-PixelRect $ci '#B29A5E' 772 388 8 18
Fill-PixelRect $ci '#B29A5E' 824 388 8 18
Draw-PixelLine $ci '#777A6D' 798 74 798 466 2

# Stone texture in the cliff face.
for ($x = 720; $x -le 1120; $x += 34) {
	Draw-PixelLine $ci '#454A46' $x 420 $x 620 1
}
for ($y = 430; $y -le 610; $y += 24) {
	Draw-PixelLine $ci '#484C47' 690 $y 1080 $y 1
}

# Continuous switchback road with a natural S-curve.
Draw-PixelLine $ci '#171815' 70 650 210 610 30
Draw-PixelLine $ci '#171815' 210 610 310 560 30
Draw-PixelLine $ci '#171815' 310 560 430 515 30
Draw-PixelLine $ci '#171815' 430 515 540 470 30
Draw-PixelLine $ci '#171815' 540 470 630 426 30
Draw-PixelLine $ci '#171815' 630 426 580 382 30
Draw-PixelLine $ci '#171815' 580 382 680 340 30
Draw-PixelLine $ci '#171815' 680 340 760 302 30
Draw-PixelLine $ci '#171815' 760 302 720 268 30
Draw-PixelLine $ci '#171815' 720 268 798 230 30

Draw-PixelLine $ci '#77705B' 70 650 210 610 16
Draw-PixelLine $ci '#77705B' 210 610 310 560 16
Draw-PixelLine $ci '#77705B' 310 560 430 515 16
Draw-PixelLine $ci '#77705B' 430 515 540 470 16
Draw-PixelLine $ci '#77705B' 540 470 630 426 16
Draw-PixelLine $ci '#77705B' 630 426 580 382 16
Draw-PixelLine $ci '#77705B' 580 382 680 340 16
Draw-PixelLine $ci '#77705B' 680 340 760 302 16
Draw-PixelLine $ci '#77705B' 760 302 720 268 16
Draw-PixelLine $ci '#77705B' 720 268 798 230 16

# Torches along the road.
foreach ($torch in @(@(210,610), @(430,515), @(580,382), @(760,302), @(798,230))) {
	Fill-PixelRect $ci '#4A3825' $torch[0] ($torch[1] - 18) 6 18
	Fill-PixelEllipse $ci '#C5A765' ($torch[0] - 5) ($torch[1] - 25) 16 16
	Fill-PixelEllipse $ci '#E0C37A' ($torch[0]) ($torch[1] - 22) 6 8
}

# Dark valley fog.
for ($fy = 0; $fy -lt 6; $fy++) {
	$fyPos = 500 + $fy * 22
	Fill-PixelEllipse $ci '#7E8A88' (80 + $fy * 210) ($fyPos - 28) 320 74 22
	Fill-PixelEllipse $ci '#8A9691' (520 + $fy * 150) ($fyPos - 18) 360 58 18
}

Save-PixelCanvas $castleIntro (Join-Path $artRoot 'intro_castle.png')
}

$backdrop = New-PixelCanvas 640 360
$g = $backdrop.Graphics
Fill-PixelRect $g '#090E19' 0 0 640 360
Fill-PixelRect $g '#0D1420' 0 54 640 56
Fill-PixelRect $g '#121A25' 0 110 640 54
Fill-PixelRect $g '#17202A' 0 164 640 56
Fill-PixelRect $g '#1A222A' 0 220 640 70
Fill-PixelRect $g '#111820' 0 290 640 70

Fill-PixelEllipse $g '#607A78' 462 31 122 122 18
Fill-PixelEllipse $g '#9BAA98' 484 53 78 78 40
Fill-PixelEllipse $g '#D1C9A6' 494 63 58 58
Fill-PixelRect $g '#A9A38A' 501 78 4 3 120
Fill-PixelRect $g '#A9A38A' 536 99 3 4 100
Fill-PixelRect $g '#A9A38A' 516 108 4 3 110

foreach ($star in @(@(48,39), @(103,74), @(159,34), @(213,83), @(414,49), @(583,38), @(570,143), @(71,137), @(449,112))) {
	Fill-PixelRect $g '#9BAFA6' $star[0] $star[1] 2 2 150
}

Fill-PixelPoly $g '#111923' @(
	@(0, 208), @(48, 166), @(89, 206), @(143, 149), @(192, 210),
	@(251, 171), @(309, 218), @(376, 154), @(427, 209), @(478, 165),
	@(542, 216), @(593, 175), @(639, 208), @(639, 310), @(0, 310)
)
Fill-PixelPoly $g '#151C25' @(
	@(0, 265), @(65, 222), @(130, 271), @(200, 224), @(270, 266),
	@(343, 218), @(411, 264), @(480, 222), @(558, 269), @(639, 221),
	@(639, 330), @(0, 330)
)

# A broken, pointed nave arch frames the cold moonlight.
Fill-PixelPoly $g '#20262B' @(
	@(117, 359), @(117, 195), @(128, 174), @(148, 153), @(180, 132),
	@(231, 101), @(279, 129), @(309, 154), @(327, 180), @(327, 359)
)
Fill-PixelPoly $g '#0C131D' @(
	@(151, 359), @(151, 210), @(164, 186), @(187, 164), @(221, 143),
	@(249, 129), @(276, 145), @(298, 165), @(309, 188), @(309, 359)
)
Fill-PixelPoly $g '#29404A' @(
	@(178, 239), @(178, 207), @(189, 190), @(216, 171),
	@(242, 154), @(268, 172), @(285, 194), @(285, 239)
)
Fill-PixelPoly $g '#42615F' @(
	@(183, 224), @(183, 207), @(199, 188), @(241, 161),
	@(278, 196), @(281, 224)
)
Draw-PixelLine $g '#B29A63' 242 156 242 238 2
Draw-PixelLine $g '#B29A63' 183 204 283 204 2
Draw-PixelLine $g '#B29A63' 196 183 242 239 1
Draw-PixelLine $g '#B29A63' 278 184 242 239 1
Fill-PixelRect $g '#101720' 185 243 97 90
Fill-PixelRect $g '#24292B' 171 246 9 92
Fill-PixelRect $g '#24292B' 291 245 10 92

# Ribbed columns and a distant transept.
Fill-PixelPoly $g '#252A2C' @(
	@(19, 359), @(19, 177), @(28, 164), @(38, 176), @(38, 359)
)
Fill-PixelPoly $g '#252A2C' @(
	@(386, 359), @(386, 185), @(397, 170), @(408, 187), @(408, 359)
)
Fill-PixelRect $g '#313431' 13 173 31 8
Fill-PixelRect $g '#313431' 380 181 34 8
Draw-PixelLine $g '#72705F' 31 185 31 327 2
Draw-PixelLine $g '#72705F' 397 192 397 327 2
Fill-PixelRect $g '#252A30' 435 222 13 116
Fill-PixelRect $g '#252A30' 600 189 11 149
Fill-PixelPoly $g '#20262B' @(
	@(425, 359), @(425, 260), @(439, 235), @(459, 218),
	@(480, 197), @(505, 180), @(529, 195), @(551, 218),
	@(572, 239), @(584, 264), @(584, 359)
)
Fill-PixelPoly $g '#0B121B' @(
	@(454, 359), @(454, 266), @(470, 242), @(503, 216),
	@(529, 203), @(552, 224), @(566, 247), @(566, 359)
)

# Chains descend from the ruined roof.
Draw-PixelLine $g '#353A38' 82 0 82 111 2
Draw-PixelLine $g '#2B3233' 87 0 87 111 1
Draw-PixelLine $g '#353A38' 351 0 351 78 2
Draw-PixelLine $g '#2B3233' 356 0 356 78 1
Draw-PixelLine $g '#353A38' 423 0 423 128 2

# Low mist and foreground silhouettes.
Fill-PixelRect $g '#89908A' 0 272 640 13 13
Fill-PixelRect $g '#78817D' 0 294 640 9 11
Fill-PixelRect $g '#0B1119' 0 324 640 36
Fill-PixelPoly $g '#11171E' @(
	@(0, 305), @(43, 298), @(70, 307), @(112, 300), @(152, 310),
	@(205, 302), @(254, 311), @(316, 301), @(362, 309), @(407, 300),
	@(458, 309), @(511, 300), @(565, 310), @(639, 302), @(639, 360), @(0, 360)
)
Save-PixelCanvas $backdrop (Join-Path $artRoot 'sunken_nave_backdrop.png')

$heroSheet = New-PixelCanvas 192 288
for ($row = 0; $row -lt 6; $row++) {
	for ($column = 0; $column -lt 6; $column++) {
		$frame = $row * 6 + $column
		$heroSheet.Graphics.SetClip(
			[System.Drawing.Rectangle]::new($column * 32, $row * 48, 32, 48),
			[System.Drawing.Drawing2D.CombineMode]::Replace
		)
		Draw-Hero $heroSheet.Graphics ($column * 32) ($row * 48) $frame
		$heroSheet.Graphics.ResetClip()
	}
}
Save-PixelCanvas $heroSheet (Join-Path $artRoot 'wanderer_sheet.png')

$wardenSheet = New-PixelCanvas 320 640
for ($row = 0; $row -lt 10; $row++) {
	for ($column = 0; $column -lt 4; $column++) {
		$frame = $row * 4 + $column
		$wardenSheet.Graphics.SetClip(
			[System.Drawing.Rectangle]::new($column * 80, $row * 64, 80, 64),
			[System.Drawing.Drawing2D.CombineMode]::Replace
		)
		Draw-Warden $wardenSheet.Graphics ($column * 80 + 20) ($row * 64 + 4) $frame
		$wardenSheet.Graphics.ResetClip()
	}
}
Save-PixelCanvas $wardenSheet (Join-Path $artRoot 'bell_warden_sheet.png')

$bell = New-PixelCanvas 24 40
Draw-PixelLine $bell.Graphics '#443D2E' 12 0 12 8 2
Fill-PixelRect $bell.Graphics '#7D633B' 7 7 10 3
Fill-PixelPoly $bell.Graphics '#54482F' @(
	@(7, 10), @(17, 10), @(20, 28), @(17, 34), @(7, 34), @(4, 28)
)
Fill-PixelPoly $bell.Graphics '#A18248' @(
	@(9, 12), @(15, 12), @(17, 27), @(14, 30), @(9, 29), @(7, 26)
)
Fill-PixelRect $bell.Graphics '#D0B36F' 4 28 16 3
Fill-PixelRect $bell.Graphics '#6B5434' 10 32 4 5
Fill-PixelRect $bell.Graphics '#D8C183' 11 13 2 12
Fill-PixelRect $bell.Graphics '#D9C38D' 7 20 2 5
Save-PixelCanvas $bell (Join-Path $artRoot 'attunement_bell.png')

# A fixed composition sheet lets the team discuss the intended final look.
$preview = New-PixelCanvas 1280 720
$pg = $preview.Graphics
$backgroundImage = [System.Drawing.Image]::FromFile((Join-Path $artRoot 'sunken_nave_backdrop.png'))
$pg.DrawImage($backgroundImage, 0, 0, 1280, 720)
$backgroundImage.Dispose()

Fill-PixelRect $pg '#343436' 0 608 670 112
Fill-PixelRect $pg '#555044' 0 608 670 7
Fill-PixelRect $pg '#303337' 810 608 470 112
Fill-PixelRect $pg '#555044' 810 608 470 7
Fill-PixelRect $pg '#393A39' 278 510 120 18
Fill-PixelRect $pg '#393A39' 432 455 126 18
Fill-PixelRect $pg '#393A39' 684 520 138 20
for ($x = 16; $x -lt 670; $x += 74) { Draw-PixelLine $pg '#292D30' $x 616 $x 718 2 }
for ($x = 826; $x -lt 1280; $x += 74) { Draw-PixelLine $pg '#292D30' $x 616 $x 718 2 }
Fill-PixelRect $pg '#080D14' 670 608 140 112

$bellImage = [System.Drawing.Image]::FromFile((Join-Path $artRoot 'attunement_bell.png'))
$pg.DrawImage($bellImage, 556, 528, 48, 80)
$bellImage.Dispose()

$heroImage = [System.Drawing.Image]::FromFile((Join-Path $artRoot 'wanderer_sheet.png'))
$pg.DrawImage($heroImage, [System.Drawing.Rectangle]::new(128, 536, 48, 72), [System.Drawing.Rectangle]::new(0, 0, 32, 48), [System.Drawing.GraphicsUnit]::Pixel)
$heroImage.Dispose()

$wardenImage = [System.Drawing.Image]::FromFile((Join-Path $artRoot 'bell_warden_sheet.png'))
$pg.DrawImage($wardenImage, [System.Drawing.Rectangle]::new(1016, 480, 128, 128), [System.Drawing.Rectangle]::new(0, 0, 80, 64), [System.Drawing.GraphicsUnit]::Pixel)
$wardenImage.Dispose()

Fill-PixelRect $pg '#0A0F18' 34 28 412 151 230
Fill-PixelRect $pg '#CBB783' 48 44 3 24
$titleFont = [System.Drawing.Font]::new('Consolas', 22, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$captionFont = [System.Drawing.Font]::new('Consolas', 12, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$textBrush = [System.Drawing.SolidBrush]::new((Get-PixelColor '#D5C9A7'))
$mutedBrush = [System.Drawing.SolidBrush]::new((Get-PixelColor '#83A5A0'))
try {
	$pg.DrawString('THE BELL BENEATH', $titleFont, $textBrush, 63, 43)
	$pg.DrawString('ACT I  /  THE SUNKEN NAVE', $captionFont, $mutedBrush, 64, 76)
	$pg.DrawString('VITALITY', $captionFont, $textBrush, 64, 111)
	$pg.DrawString('STAMINA', $captionFont, $textBrush, 64, 144)
	$pg.DrawString('STYLE: VANGUARD  /  1-3 TO CHANGE', $captionFont, $mutedBrush, 64, 165)
} finally {
	$titleFont.Dispose()
	$captionFont.Dispose()
	$textBrush.Dispose()
	$mutedBrush.Dispose()
}
Fill-PixelRect $pg '#25242A' 152 114 260 12
Fill-PixelRect $pg '#913B3E' 152 114 211 12
Fill-PixelRect $pg '#25242A' 152 147 260 9
Fill-PixelRect $pg '#508C81' 152 147 184 9
Fill-PixelRect $pg '#10141B' 796 28 430 82 210
$objectiveFont = [System.Drawing.Font]::new('Consolas', 15, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
$bossFont = [System.Drawing.Font]::new('Consolas', 12, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$objectiveBrush = [System.Drawing.SolidBrush]::new((Get-PixelColor '#D5C9A7'))
$bossBrush = [System.Drawing.SolidBrush]::new((Get-PixelColor '#BD8870'))
try {
	$pg.DrawString('Find the bell and attune it.', $objectiveFont, $objectiveBrush, 815, 42)
	$pg.DrawString('THE BELL-WARDEN', $bossFont, $bossBrush, 815, 78)
} finally {
	$objectiveFont.Dispose()
	$bossFont.Dispose()
	$objectiveBrush.Dispose()
	$bossBrush.Dispose()
}
Fill-PixelRect $pg '#322528' 815 101 340 10
Fill-PixelRect $pg '#A4473B' 815 101 340 10
Fill-PixelRect $pg '#0A0F18' 0 664 1280 56 220
$controlsFont = [System.Drawing.Font]::new('Consolas', 13, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
$controlsBrush = [System.Drawing.SolidBrush]::new((Get-PixelColor '#B5B4A8'))
try { $pg.DrawString('A / D MOVE     SPACE JUMP     SHIFT DODGE     Q GUARD     J STRIKE     E RING     1-3 STYLE     F3 HITBOXES', $controlsFont, $controlsBrush, 44, 685) }
finally {
	$controlsFont.Dispose()
	$controlsBrush.Dispose()
}
Save-PixelCanvas $preview (Join-Path $artRoot 'first_bell_concept.png')

Write-Output "Generated pixel-art PNGs in $artRoot"
