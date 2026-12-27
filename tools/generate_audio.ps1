Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;

public static class BellBeneathAudio
{
	private const int Rate = 22050;
	private const double Tau = Math.PI * 2.0;
	private static readonly double[] BellFrequencies = { 174.6, 262.7, 397.3, 581.4, 819.1, 1132.3, 1534.0, 2011.0 };
	private static readonly double[] BellStrengths = { 0.30, 0.19, 0.15, 0.11, 0.075, 0.05, 0.032, 0.018 };
	private static readonly double[] BellDecays = { 0.58, 0.72, 0.91, 1.18, 1.52, 1.92, 2.35, 2.8 };

	private static double Periodic(double frequency, double duration)
	{
		return Math.Round(frequency * duration) / duration;
	}

	private static void AddRoom(double[][] channels, double amount)
	{
		int channelCount = channels.Length;
		int frameCount = channels[0].Length;
		double[][] dry = new double[channelCount][];
		for (int channel = 0; channel < channelCount; channel++)
			dry[channel] = (double[])channels[channel].Clone();

		int[] delays = { 37, 61, 89, 127 };
		double[] reflections = { 0.28, 0.20, 0.13, 0.08 };
		for (int tap = 0; tap < delays.Length; tap++)
			delays[tap] = (int)Math.Round(Rate * delays[tap] / 1000.0);

		for (int frame = 0; frame < frameCount; frame++)
		{
			for (int channel = 0; channel < channelCount; channel++)
			{
				double echo = 0.0;
				for (int tap = 0; tap < delays.Length; tap++)
				{
					int delayedFrame = frame - delays[tap];
					if (delayedFrame >= 0)
					{
						int sourceChannel = (channel + (tap % 2 == 0 ? 1 : 0)) % channelCount;
						echo += dry[sourceChannel][delayedFrame] * reflections[tap];
					}
				}
				channels[channel][frame] = dry[channel][frame] + echo * amount;
			}
		}
	}

	private static void WriteWav(string path, double[][] channels, double roomAmount = 0.0)
	{
		if (roomAmount > 0.0)
			AddRoom(channels, roomAmount);
		int channelCount = channels.Length;
		int frameCount = channels[0].Length;
		int dataBytes = frameCount * channelCount * 2;
		using (var writer = new BinaryWriter(File.Create(path)))
		{
			writer.Write(Encoding.ASCII.GetBytes("RIFF"));
			writer.Write(36 + dataBytes);
			writer.Write(Encoding.ASCII.GetBytes("WAVE"));
			writer.Write(Encoding.ASCII.GetBytes("fmt "));
			writer.Write(16);
			writer.Write((short)1);
			writer.Write((short)channelCount);
			writer.Write(Rate);
			writer.Write(Rate * channelCount * 2);
			writer.Write((short)(channelCount * 2));
			writer.Write((short)16);
			writer.Write(Encoding.ASCII.GetBytes("data"));
			writer.Write(dataBytes);
			for (int i = 0; i < frameCount; i++)
			{
				for (int channel = 0; channel < channelCount; channel++)
				{
					double sample = channels[channel][i];
					double magnitude = Math.Abs(sample);
					if (magnitude > 0.94)
						sample = Math.Sign(sample) * (0.94 + 0.05 * Math.Tanh((magnitude - 0.94) / 0.05));
					writer.Write((short)Math.Round(sample * 32767.0));
				}
			}
		}
	}

	private static double BellTone(double time)
	{
		if (time < 0.0 || time > 5.0) return 0.0;
		double output = 0.0;
		for (int i = 0; i < BellFrequencies.Length; i++)
		{
			double beating = 0.008 * Math.Sin(Tau * (0.41 + i * 0.047) * time);
			output += BellStrengths[i] * Math.Exp(-time * BellDecays[i])
				* Math.Sin(Tau * BellFrequencies[i] * time + beating);
		}
		return output + Math.Exp(-time * 1.4) * Math.Sin(Tau * 41.2 * time) * 0.12;
	}

	public static void Generate(string directory)
	{
		Directory.CreateDirectory(directory);
		CreateAmbience(Path.Combine(directory, "nave_ambience.wav"));
		CreateBell(Path.Combine(directory, "distant_bell.wav"));
		CreateStep(Path.Combine(directory, "stone_step.wav"));
		CreateWhoosh(Path.Combine(directory, "blade_swing.wav"), 0.34, 0.8, true, 409, 0);
		CreateWhoosh(Path.Combine(directory, "warden_overhead.wav"), 0.48, 0.94, true, 701, 1);
		CreateWhoosh(Path.Combine(directory, "warden_sweep.wav"), 0.58, 0.82, true, 902, 2);
		CreateWhoosh(Path.Combine(directory, "warden_thrust.wav"), 0.26, 0.68, true, 1103, 3);
		CreateWhoosh(Path.Combine(directory, "dodge_whoosh.wav"), 0.42, 0.55, false, 1307, 4);
		CreateWindup(Path.Combine(directory, "warden_windup.wav"));
		CreateImpact(Path.Combine(directory, "warden_slam.wav"));
		CreateClang(Path.Combine(directory, "guard_clang.wav"));
		CreateArmorImpact(Path.Combine(directory, "armor_impact.wav"));
		CreateHurt(Path.Combine(directory, "player_hurt.wav"));
		CreateDeath(Path.Combine(directory, "death_fall.wav"));
	}

	private static void CreateAmbience(string path)
	{
		const double duration = 24.0;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(4019);
		const int partialCount = 44;
		var frequencies = new double[partialCount];
		var phases = new double[partialCount];
		var amplitudes = new double[partialCount];
		for (int p = 0; p < partialCount; p++)
		{
			frequencies[p] = Periodic(110.0 + random.NextDouble() * 2050.0, duration);
			phases[p] = random.NextDouble() * Tau;
			amplitudes[p] = 0.012 / Math.Sqrt(partialCount) / (0.72 + p * 0.018);
		}
		double[] drones = {
			Periodic(49.0, duration),
			Periodic(55.0, duration),
			Periodic(82.4, duration),
			Periodic(110.0, duration),
			Periodic(164.8, duration)
		};
		double[] droneAmplitudes = { 0.07, 0.065, 0.045, 0.022, 0.01 };
		double windLow = 0.0;
		double hissLow = 0.0;

		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double airNoise = random.NextDouble() * 2.0 - 1.0;
			windLow += (airNoise - windLow) * 0.014;
			hissLow += (airNoise - hissLow) * 0.075;
			double gust = 0.72 + 0.28 * Math.Sin(Tau * 0.11 * time + 1.1);
			double swell = 0.72 + 0.18 * Math.Sin(Tau * 2.0 * time / duration + 0.5)
				+ 0.1 * Math.Sin(Tau * 5.0 * time / duration + 2.2);
			double fade = Math.Min(1.0, Math.Min(time / 2.0, (duration - time) / 2.0));
			double drone = 0.0;
			for (int p = 0; p < drones.Length; p++)
				drone += droneAmplitudes[p] * Math.Sin(Tau * drones[p] * time);

			double airyLeft = 0.0;
			double airyRight = 0.0;
			for (int p = 0; p < partialCount; p++)
			{
				airyLeft += amplitudes[p] * Math.Sin(Tau * frequencies[p] * time + phases[p]);
				airyRight += amplitudes[p] * Math.Sin(Tau * frequencies[p] * time + phases[p] + 0.17);
			}
			double cavernAir = gust * (windLow * 0.22 + (airNoise - hissLow) * 0.012);
			output[0][i] = fade * swell * (drone + airyLeft + cavernAir);
			output[1][i] = fade * swell * (drone + airyRight + cavernAir * 0.92);
		}
		WriteWav(path, output);
	}

	private static void CreateBell(string path)
	{
		const double duration = 5.0;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(4911);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.12;
			double strike = Math.Exp(-time * 88.0) * (noise - lowPass) * 0.12
				+ Math.Exp(-time * 38.0) * Math.Sin(Tau * 2470.0 * time) * 0.035;
			output[0][i] = BellTone(time) * 0.68
				+ BellTone(time - 0.13) * 0.17
				+ BellTone(time - 0.29) * 0.08
				+ strike;
			output[1][i] = BellTone(time) * 0.66
				+ BellTone(time - 0.16) * 0.16
				+ BellTone(time - 0.34) * 0.08
				+ strike * 0.9;
		}
		WriteWav(path, output, 0.22);
	}

	private static void CreateStep(string path)
	{
		const double duration = 0.16;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(821);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.11;
			double envelope = Math.Exp(-time * 36.0);
			double thud = Math.Sin(Tau * (74.0 - time * 95.0) * time) * 0.4;
			double stoneBody = Math.Sin(Tau * 184.0 * time) * Math.Exp(-time * 55.0) * 0.08;
			double grit = (noise - lowPass) * 0.13 + lowPass * 0.055;
			double scrape = Math.Exp(-time * 23.0) * noise * 0.045;
			double sample = envelope * (thud + stoneBody + grit + scrape);
			output[0][i] = sample;
			output[1][i] = sample * (0.9 + 0.05 * Math.Sin(Tau * time / duration));
		}
		WriteWav(path, output, 0.08);
	}

	private static void CreateWhoosh(string path, double duration, double strength, bool metallic, int seed, int style)
	{
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(seed);
		double lowPass = 0.0;
		double startFrequency = 180.0;
		double endFrequency = 920.0;
		double bodyFrequency = 115.0;
		switch (style)
		{
			case 1:
				startFrequency = 86.0;
				endFrequency = 270.0;
				bodyFrequency = 59.0;
				break;
			case 2:
				startFrequency = 135.0;
				endFrequency = 640.0;
				bodyFrequency = 102.0;
				break;
			case 3:
				startFrequency = 340.0;
				endFrequency = 1750.0;
				bodyFrequency = 188.0;
				break;
			case 4:
				startFrequency = 620.0;
				endFrequency = 155.0;
				bodyFrequency = 72.0;
				break;
		}
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double phase = time / duration;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.12;
			double envelope = Math.Pow(Math.Sin(Math.PI * phase), style == 4 ? 1.05 : 1.35);
			double sweepPhase = Tau * (startFrequency * time
				+ (endFrequency - startFrequency) * time * time / (2.0 * duration));
			double sweep = Math.Sin(sweepPhase) * (style == 3 ? 0.17 : 0.12);
			double body = Math.Sin(Tau * bodyFrequency * time) * Math.Exp(-phase * 2.4) * 0.075;
			double edgePhase = style == 3 ? 0.78 : 0.68;
			double edgeWidth = style == 3 ? 0.09 : 0.12;
			double edge = metallic
				? Math.Exp(-Math.Pow((phase - edgePhase) / edgeWidth, 2.0))
					* (Math.Sin(Tau * (style == 3 ? 1740.0 : 1037.0) * time) * 0.1
						+ Math.Sin(Tau * (style == 3 ? 2611.0 : 1561.0) * time) * 0.055)
				: 0.0;
			double air = (noise - lowPass) * (style == 2 ? 0.16 : 0.11) + lowPass * 0.4;
			double sample = strength * envelope * (air + sweep + body) + edge;
			output[0][i] = sample;
			output[1][i] = sample * (0.93 + phase * 0.06);
		}
		WriteWav(path, output, style == 4 ? 0.08 : 0.15);
	}

	private static void CreateWindup(string path)
	{
		const double duration = 0.86;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(552);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double phase = time / duration;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.07;
			double envelope = phase * phase;
			double pulse = 0.78 + 0.22 * Math.Sin(Tau * (1.15 * time + phase * 0.8));
			double rumble = Math.Sin(Tau * (43.0 + phase * 18.0) * time) * 0.44;
			double metal = Math.Sin(Tau * (130.0 + phase * 95.0) * time) * 0.14;
			double shimmer = Math.Sin(Tau * (310.0 + phase * phase * 860.0) * time) * 0.085;
			double air = lowPass * 0.3 + (noise - lowPass) * 0.055;
			double sample = envelope * pulse * (rumble + metal + shimmer + air);
			output[0][i] = sample;
			output[1][i] = sample * 0.9 + envelope * shimmer * 0.08;
		}
		WriteWav(path, output, 0.14);
	}

	private static void CreateImpact(string path)
	{
		const double duration = 0.82;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(308);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.16;
			double thump = Math.Exp(-time * 7.0) * Math.Sin(Tau * (54.0 - time * 12.0) * time) * 0.67;
			double sub = Math.Exp(-time * 3.7) * Math.Sin(Tau * 35.0 * time) * 0.24;
			double ring = Math.Exp(-time * 4.9) * (
				Math.Sin(Tau * 173.0 * time) * 0.2
				+ Math.Sin(Tau * 287.0 * time) * 0.1);
			double crack = Math.Exp(-time * 48.0) * (noise - lowPass) * 0.32;
			double debris = Math.Exp(-time * 12.0) * lowPass * 0.08;
			double sample = thump + sub + ring + crack + debris;
			output[0][i] = sample;
			output[1][i] = sample * 0.88 + Math.Exp(-time * 48.0) * (noise - lowPass) * 0.025;
		}
		WriteWav(path, output, 0.23);
	}

	private static void CreateClang(string path)
	{
		const double duration = 0.48;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(993);
		double lowPass = 0.0;
		double[] modes = { 418.0, 637.0, 951.0, 1433.0, 2077.0, 2781.0 };
		double[] strengths = { 0.27, 0.22, 0.16, 0.12, 0.075, 0.045 };
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.2;
			double ring = 0.0;
			for (int mode = 0; mode < modes.Length; mode++)
			{
				double decay = 7.0 + mode * 1.4;
				double beat = Math.Sin(Tau * (0.7 + mode * 0.13) * time) * 0.004;
				ring += Math.Exp(-time * decay) * strengths[mode]
					* Math.Sin(Tau * modes[mode] * time + beat);
			}
			double body = Math.Exp(-time * 18.0) * Math.Sin(Tau * 196.0 * time) * 0.11;
			double sample = ring + body + Math.Exp(-time * 38.0) * (noise - lowPass) * 0.28;
			output[0][i] = sample;
			output[1][i] = sample * 0.91 + ring * 0.035;
		}
		WriteWav(path, output, 0.24);
	}

	private static void CreateHurt(string path)
	{
		const double duration = 0.42;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(714);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.07;
			double envelope = Math.Exp(-time * 9.5);
			double body = Math.Sin(Tau * (78.0 - time * 42.0) * time) * 0.36;
			double breath = lowPass * 0.2 + (noise - lowPass) * Math.Exp(-time * 8.0) * 0.07;
			double sting = Math.Exp(-time * 38.0) * Math.Sin(Tau * 690.0 * time) * 0.055;
			double sample = envelope * (body + breath + sting);
			output[0][i] = sample;
			output[1][i] = sample * 0.86 + sting * 0.12;
		}
		WriteWav(path, output, 0.1);
	}

	private static void CreateArmorImpact(string path)
	{
		const double duration = 0.31;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(609);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.18;
			double ring = Math.Exp(-time * 15.0) * (
				Math.Sin(Tau * 158.0 * time) * 0.27
				+ Math.Sin(Tau * 232.0 * time) * 0.24
				+ Math.Sin(Tau * 347.0 * time) * 0.18
				+ Math.Sin(Tau * 521.0 * time) * 0.1);
			double thud = Math.Exp(-time * 24.0) * Math.Sin(Tau * 79.0 * time) * 0.19;
			double crack = Math.Exp(-time * 45.0) * (noise - lowPass) * 0.29;
			double sample = ring + thud + crack;
			output[0][i] = sample;
			output[1][i] = sample * 0.94 + ring * 0.025;
		}
		WriteWav(path, output, 0.17);
	}

	private static void CreateDeath(string path)
	{
		const double duration = 1.15;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(188);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double phase = time / duration;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.06;
			double fade = Math.Pow(1.0 - phase, 1.4);
			double glide = Math.Sin(Tau * (92.0 * time - 24.0 * time * time)) * 0.32;
			double lowFall = Math.Sin(Tau * (47.0 * time - 9.0 * time * time)) * 0.18;
			double breath = lowPass * 0.22 + (noise - lowPass) * 0.06;
			double sample = fade * (glide + lowFall + breath);
			output[0][i] = sample;
			output[1][i] = sample * 0.9 + fade * glide * 0.035;
		}
		WriteWav(path, output, 0.2);
	}
}
"@

$projectRoot = Split-Path -Parent $PSScriptRoot
$audioRoot = Join-Path $projectRoot 'audio'
[BellBeneathAudio]::Generate($audioRoot)
Write-Output "Generated atmospheric WAV assets in $audioRoot"
