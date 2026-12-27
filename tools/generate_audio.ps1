Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;

public static class BellBeneathAudio
{
	private const int Rate = 22050;
	private const double Tau = Math.PI * 2.0;

	private static double Periodic(double frequency, double duration)
	{
		return Math.Round(frequency * duration) / duration;
	}

	private static void WriteWav(string path, double[][] channels)
	{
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
					double sample = Math.Max(-1.0, Math.Min(1.0, channels[channel][i]));
					writer.Write((short)Math.Round(sample * 32767.0));
				}
			}
		}
	}

	private static double BellTone(double time)
	{
		if (time < 0.0 || time > 4.0) return 0.0;
		double[] frequencies = { 176.0, 263.0, 397.0, 581.0, 817.0, 1127.0 };
		double[] strengths = { 0.42, 0.26, 0.19, 0.13, 0.08, 0.045 };
		double output = 0.0;
		for (int i = 0; i < frequencies.Length; i++)
		{
			double decay = 0.95 + i * 0.2;
			double frequency = frequencies[i] + 2.0 * Math.Sin(time * (1.7 + i * 0.13));
			output += strengths[i] * Math.Exp(-time * decay) * Math.Sin(Tau * frequency * time);
		}
		return output;
	}

	public static void Generate(string directory)
	{
		Directory.CreateDirectory(directory);
		CreateAmbience(Path.Combine(directory, "nave_ambience.wav"));
		CreateBell(Path.Combine(directory, "distant_bell.wav"));
		CreateStep(Path.Combine(directory, "stone_step.wav"));
		CreateWhoosh(Path.Combine(directory, "blade_swing.wav"), 0.34, 0.8, true);
		CreateWhoosh(Path.Combine(directory, "warden_overhead.wav"), 0.48, 0.94, true);
		CreateWhoosh(Path.Combine(directory, "warden_sweep.wav"), 0.58, 0.82, true);
		CreateWhoosh(Path.Combine(directory, "warden_thrust.wav"), 0.26, 0.68, true);
		CreateWhoosh(Path.Combine(directory, "dodge_whoosh.wav"), 0.42, 0.55, false);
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

		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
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
			output[0][i] = fade * swell * (drone + airyLeft);
			output[1][i] = fade * swell * (drone + airyRight);
		}
		WriteWav(path, output);
	}

	private static void CreateBell(string path)
	{
		const double duration = 4.2;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			output[0][i] = BellTone(time) * 0.52
				+ BellTone(time - 0.13) * 0.19
				+ BellTone(time - 0.29) * 0.1;
			output[1][i] = BellTone(time) * 0.5
				+ BellTone(time - 0.16) * 0.18
				+ BellTone(time - 0.34) * 0.09;
		}
		WriteWav(path, output);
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
			double thud = Math.Sin(Tau * (72.0 - time * 90.0) * time) * 0.38;
			double grit = (noise - lowPass) * 0.16;
			double sample = envelope * (thud + grit);
			output[0][i] = sample;
			output[1][i] = sample * 0.92;
		}
		WriteWav(path, output);
	}

	private static void CreateWhoosh(string path, double duration, double strength, bool metallic)
	{
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(duration < 0.4 ? 208 : 409);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double phase = time / duration;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.12;
			double envelope = Math.Pow(Math.Sin(Math.PI * phase), 1.4);
			double sweep = Math.Sin(Tau * (175.0 + phase * 520.0) * time) * 0.13;
			double edge = metallic
				? Math.Exp(-Math.Pow((phase - 0.72) / 0.12, 2.0))
					* (Math.Sin(Tau * 1037.0 * time) * 0.11 + Math.Sin(Tau * 1561.0 * time) * 0.06)
				: 0.0;
			double sample = strength * envelope * (noise * 0.22 + lowPass * 0.42 + sweep) + edge;
			output[0][i] = sample;
			output[1][i] = sample * (0.93 + phase * 0.06);
		}
		WriteWav(path, output);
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
			double rumble = Math.Sin(Tau * (43.0 + phase * 18.0) * time) * 0.45;
			double metal = Math.Sin(Tau * (130.0 + phase * 95.0) * time) * 0.14;
			double sample = envelope * (rumble + metal + lowPass * 0.42);
			output[0][i] = sample;
			output[1][i] = sample * 0.9;
		}
		WriteWav(path, output);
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
			double thump = Math.Exp(-time * 8.0) * Math.Sin(Tau * 56.0 * time) * 0.72;
			double ring = Math.Exp(-time * 5.8) * Math.Sin(Tau * 189.0 * time) * 0.21;
			double crack = Math.Exp(-time * 43.0) * (noise - lowPass) * 0.3;
			double sample = thump + ring + crack;
			output[0][i] = sample;
			output[1][i] = sample * 0.88;
		}
		WriteWav(path, output);
	}

	private static void CreateClang(string path)
	{
		const double duration = 0.48;
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(993);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.2;
			double ring = Math.Exp(-time * 10.0) * (
				Math.Sin(Tau * 612.0 * time) * 0.34
				+ Math.Sin(Tau * 947.0 * time) * 0.22
				+ Math.Sin(Tau * 1286.0 * time) * 0.12);
			double sample = ring + Math.Exp(-time * 34.0) * (noise - lowPass) * 0.24;
			output[0][i] = sample;
			output[1][i] = sample * 0.91;
		}
		WriteWav(path, output);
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
			double envelope = Math.Exp(-time * 12.0);
			double body = Math.Sin(Tau * (88.0 - time * 55.0) * time) * 0.38;
			double sample = envelope * (body + lowPass * 0.3);
			output[0][i] = sample;
			output[1][i] = sample * 0.86;
		}
		WriteWav(path, output);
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
			double ring = Math.Exp(-time * 17.0) * (
				Math.Sin(Tau * 232.0 * time) * 0.29
				+ Math.Sin(Tau * 347.0 * time) * 0.19
				+ Math.Sin(Tau * 521.0 * time) * 0.12);
			double crack = Math.Exp(-time * 38.0) * (noise - lowPass) * 0.27;
			double sample = ring + crack;
			output[0][i] = sample;
			output[1][i] = sample * 0.94;
		}
		WriteWav(path, output);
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
			double descending = Math.Sin(Tau * (92.0 - phase * 54.0) * time) * 0.34;
			double sample = fade * (descending + lowPass * 0.28);
			output[0][i] = sample;
			output[1][i] = sample * 0.9;
		}
		WriteWav(path, output);
	}
}
"@

$projectRoot = Split-Path -Parent $PSScriptRoot
$audioRoot = Join-Path $projectRoot 'audio'
[BellBeneathAudio]::Generate($audioRoot)
Write-Output "Generated atmospheric WAV assets in $audioRoot"
