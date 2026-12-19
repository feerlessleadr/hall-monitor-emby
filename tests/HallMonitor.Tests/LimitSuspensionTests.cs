using System;
using Xunit;

namespace HallMonitor.Tests;

public class LimitSuspensionTests
{
	private static readonly TimeZoneInfo Zone = TimeZoneInfo.FindSystemTimeZoneById(OperatingSystem.IsWindows() ? "Eastern Standard Time" : "America/New_York");

	private static DateTime Utc(int y, int m, int d, int h, int min = 0) => new DateTime(y, m, d, h, min, 0, DateTimeKind.Utc);

	[Fact]
	public void IsActive_OnlyWhileInTheFuture()
	{
		DateTime now = Utc(2026, 12, 18, 12);
		Assert.True(LimitSuspension.IsActive(now.AddMinutes(1), now));
		Assert.False(LimitSuspension.IsActive(now, now));
		Assert.False(LimitSuspension.IsActive(DateTime.MinValue, now));
	}

	[Fact]
	public void MidnightReset_AfternoonEndsAtNextLocalMidnight()
	{
		// 2026-12-18 17:00 UTC = 12:00 EST; next local midnight = 2026-12-19 00:00 EST = 05:00 UTC.
		Assert.Equal(Utc(2026, 12, 19, 5), LimitSuspension.NextDailyReset(Utc(2026, 12, 18, 17), 0.0, Zone));
	}

	[Fact]
	public void FourAmReset_BeforeFourAmEndsThatSameMorning()
	{
		// 2026-12-18 06:00 UTC = 01:00 EST; reset 4 AM = 09:00 UTC the same day.
		Assert.Equal(Utc(2026, 12, 18, 9), LimitSuspension.NextDailyReset(Utc(2026, 12, 18, 6), 4.0, Zone));
	}

	[Fact]
	public void FourAmReset_AfterFourAmEndsTomorrow()
	{
		// 2026-12-18 17:00 UTC = 12:00 EST; next 4 AM = 2026-12-19 09:00 UTC.
		Assert.Equal(Utc(2026, 12, 19, 9), LimitSuspension.NextDailyReset(Utc(2026, 12, 18, 17), 4.0, Zone));
	}

	[Fact]
	public void ExactlyAtResetTime_EndsTomorrow()
	{
		Assert.Equal(Utc(2026, 12, 19, 9), LimitSuspension.NextDailyReset(Utc(2026, 12, 18, 9), 4.0, Zone));
	}

	[Fact]
	public void FractionalHour_IsHonoured()
	{
		// 4:30 AM EST = 09:30 UTC.
		Assert.Equal(Utc(2026, 12, 18, 9, 30), LimitSuspension.NextDailyReset(Utc(2026, 12, 18, 6), 4.5, Zone));
	}

	[Fact]
	public void SpringForward_NonexistentResetTimeMovesForward()
	{
		// 2027-03-14 02:30 local does not exist in New York (2:00 jumps to 3:00). The suspension must still end, shortly after the jump.
		DateTime until = LimitSuspension.NextDailyReset(Utc(2027, 3, 14, 3), 2.5, Zone);
		Assert.True(until > Utc(2027, 3, 14, 3));
		Assert.True(until <= Utc(2027, 3, 14, 8));
	}

	[Fact]
	public void OutOfRangeHour_IsClamped()
	{
		DateTime until = LimitSuspension.NextDailyReset(Utc(2026, 12, 18, 17), 99.0, Zone);
		Assert.True(until > Utc(2026, 12, 18, 17));
		Assert.True(until <= Utc(2026, 12, 19, 6));
	}

	[Fact]
	public void SuspendedUser_IsNotExceeded_ByTheCalculatorAloneButTheFlagIsPlainData()
	{
		UserWatchData data = new UserWatchData { LimitsSuspendedUntil = Utc(2026, 12, 19, 9) };
		Assert.Equal(Utc(2026, 12, 19, 9), data.LimitsSuspendedUntil);
		Assert.Equal(DateTime.MinValue, new UserWatchData().LimitsSuspendedUntil);
	}
}
