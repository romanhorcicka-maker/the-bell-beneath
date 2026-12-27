Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;

public static class BellBeneathUndeadAudio
{
	private const int Rate = 22050;
	private const double Tau = Math.PI * 2.0;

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
			for (int frame = 0; frame < frameCount; frame++)
			{
				for (int channel = 0; channel < channelCount; channel++)
				{
					double sample = channels[channel][frame];
					double magnitude = Math.Abs(sample);
					if (magnitude > 0.94)
						sample = Math.Sign(sample) * (0.94 + 0.05 * Math.Tanh((magnitude - 0.94) / 0.05));
					writer.Write((short)Math.Round(sample * 32767.0));
				}
			}
		}
	}

	private static void CreateSound(string directory, string name, int seed, double duration)
	{
		int count = (int)(Rate * duration);
		double[][] output = { new double[count], new double[count] };
		var random = new Random(seed);
		double lowPass = 0.0;
		for (int i = 0; i < count; i++)
		{
			double time = i / (double)Rate;
			double phase = time / duration;
			double noise = random.NextDouble() * 2.0 - 1.0;
			lowPass += (noise - lowPass) * 0.085;
			double envelope;
			double tone;
			double texture;
			double transient = 0.0;
			switch (name)
			{
				case "skeleton_windup":
					envelope = phase * phase;
					tone = Math.Sin(Tau * (260.0 + phase * 540.0) * time) * 0.22
						+ Math.Sin(Tau * (720.0 + phase * 660.0) * time) * 0.12
						+ Math.Sin(Tau * 1540.0 * time) * 0.035;
					double windupClacks = Math.Exp(-Math.Pow((phase - 0.28) / 0.035, 2.0)) * 0.38
						+ Math.Exp(-Math.Pow((phase - 0.72) / 0.028, 2.0)) * 0.52;
					texture = (noise - lowPass) * 0.1;
					transient = windupClacks * Math.Exp(-time * 3.0)
						* ((noise - lowPass) * 0.32 + Math.Sin(Tau * 1820.0 * time) * 0.16);
					break;
				case "skeleton_attack":
					envelope = Math.Pow(Math.Sin(Math.PI * phase), 1.15);
					tone = Math.Sin(Tau * (180.0 + phase * 360.0) * time) * 0.14
						+ Math.Sin(Tau * 1180.0 * time) * Math.Exp(-Math.Pow((phase - 0.68) / 0.12, 2.0)) * 0.24
						+ Math.Sin(Tau * 2310.0 * time) * Math.Exp(-time * 15.0) * 0.07;
					texture = (noise - lowPass) * 0.3 + lowPass * 0.04;
					break;
				case "skeleton_hit":
					envelope = Math.Exp(-time * 20.0);
					tone = Math.Sin(Tau * 264.0 * time) * 0.16
						+ Math.Sin(Tau * 397.0 * time) * 0.24
						+ Math.Sin(Tau * 860.0 * time) * 0.14
						+ Math.Sin(Tau * 1510.0 * time) * 0.06;
					texture = (noise - lowPass) * 0.34;
					break;
				case "skeleton_death":
					envelope = Math.Exp(-time * 3.1) * (0.42 + 0.58 * Math.Abs(Math.Sin(Tau * 8.0 * time)));
					tone = Math.Sin(Tau * (510.0 - phase * 210.0) * time) * 0.16;
					texture = (noise - lowPass) * 0.36 + lowPass * 0.12;
					transient = (Math.Exp(-Math.Pow((phase - 0.26) / 0.035, 2.0)) * 0.34
						+ Math.Exp(-Math.Pow((phase - 0.49) / 0.05, 2.0)) * 0.25
						+ Math.Exp(-Math.Pow((phase - 0.71) / 0.06, 2.0)) * 0.16)
						* (noise - lowPass) * 0.34;
					break;
				case "zombie_windup":
					envelope = phase * phase * (0.8 + 0.2 * Math.Sin(Tau * 4.0 * phase));
					tone = Math.Sin(Tau * (54.0 + phase * 29.0) * time) * 0.42
						+ Math.Sin(Tau * (108.0 + phase * 46.0) * time) * 0.17
						+ Math.Sin(Tau * (196.0 + phase * 42.0) * time) * 0.085;
					texture = lowPass * 0.32 + (noise - lowPass) * 0.065;
					break;
				case "zombie_attack":
					envelope = Math.Exp(-time * 4.0) * Math.Min(1.0, phase * 18.0);
					tone = Math.Sin(Tau * (72.0 - phase * 30.0) * time) * 0.62
						+ Math.Sin(Tau * 145.0 * time) * 0.18
						+ Math.Sin(Tau * 420.0 * time) * Math.Exp(-time * 19.0) * 0.06;
					texture = (noise - lowPass) * Math.Exp(-time * 10.0) * 0.38
						+ lowPass * Math.Exp(-time * 7.0) * 0.08;
					break;
				case "zombie_hit":
					envelope = Math.Exp(-time * 11.0);
					tone = Math.Sin(Tau * (68.0 - phase * 28.0) * time) * 0.38
						+ Math.Sin(Tau * 137.0 * time) * 0.13;
					texture = (noise - lowPass) * Math.Exp(-time * 8.0) * 0.44
						+ lowPass * Math.Exp(-time * 9.0) * 0.14;
					break;
				default:
					envelope = Math.Pow(1.0 - phase, 1.5);
					tone = Math.Sin(Tau * (112.0 - phase * 66.0) * time) * 0.46
						+ Math.Sin(Tau * (218.0 - phase * 90.0) * time) * 0.13
						+ Math.Sin(Tau * 302.0 * time) * Math.Exp(-time * 4.0) * 0.055;
					texture = lowPass * 0.42 + (noise - lowPass) * 0.12;
					break;
			}

			double sample = envelope * (tone + texture) + transient;
			output[0][i] = sample;
			output[1][i] = sample * (0.9 + 0.08 * Math.Sin(Tau * phase)) + transient * 0.04;
		}
		double roomAmount = name.Contains("death") ? 0.18 : name.Contains("hit") || name.Contains("attack") ? 0.13 : 0.1;
		WriteWav(Path.Combine(directory, name + ".wav"), output, roomAmount);
	}

	public static void Generate(string directory)
	{
		Directory.CreateDirectory(directory);
		CreateSound(directory, "skeleton_windup", 1321, 0.62);
		CreateSound(directory, "skeleton_attack", 2217, 0.34);
		CreateSound(directory, "skeleton_hit", 3119, 0.28);
		CreateSound(directory, "skeleton_death", 4073, 0.82);
		CreateSound(directory, "zombie_windup", 5129, 0.96);
		CreateSound(directory, "zombie_attack", 6131, 0.72);
		CreateSound(directory, "zombie_hit", 7127, 0.42);
		CreateSound(directory, "zombie_death", 8123, 1.12);
	}
}
"@

$projectRoot = Split-Path -Parent $PSScriptRoot
$audioRoot = Join-Path $projectRoot 'audio'
[BellBeneathUndeadAudio]::Generate($audioRoot)
Write-Output "Generated distinct skeleton and zombie combat sounds in $audioRoot"
