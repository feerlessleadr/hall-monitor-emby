using System;

namespace HallMonitor;

/// <summary>
/// Rules for "limit off for the rest of the day". A suspension ends at the user's next daily reset time (the same boundary as "a fresh day"),
/// not at midnight. Plain C# without Emby types (unit tested).
/// </summary>
public static class LimitSuspension
{
	/// <summary>True while the suspension has not ended. <see cref="DateTime.MinValue"/> (the default) means not suspended.</summary>
	public static bool IsActive(DateTime suspendedUntilUtc, DateTime nowUtc)
	{
		return suspendedUntilUtc > nowUtc;
	}

	/// <summary>
	/// The next moment (UTC) the daily reset time of day (<paramref name="resetHour"/>, local hours, may have a fraction) is reached after
	/// <paramref name="nowUtc"/>. A moment that does not exist because of a daylight saving jump moves forward by the size of the jump.
	/// </summary>
	public static DateTime NextDailyReset(DateTime nowUtc, double resetHour, TimeZoneInfo zone)
	{
		DateTime utc = DateTime.SpecifyKind(nowUtc, DateTimeKind.Utc);
		DateTime localNow = TimeZoneInfo.ConvertTimeFromUtc(utc, zone);
		double hour = Math.Min(Math.Max(resetHour, 0.0), 23.99);
		DateTime candidate = DateTime.SpecifyKind(localNow.Date.AddHours(hour), DateTimeKind.Unspecified);
		DateTime result = ToUtc(candidate, zone);
		if (result <= utc)
		{
			result = ToUtc(DateTime.SpecifyKind(localNow.Date.AddDays(1.0).AddHours(hour), DateTimeKind.Unspecified), zone);
		}
		return result;
	}

	private static DateTime ToUtc(DateTime unspecifiedLocal, TimeZoneInfo zone)
	{
		DateTime local = unspecifiedLocal;
		while (zone.IsInvalidTime(local))
		{
			local = local.AddMinutes(30.0);
		}
		return TimeZoneInfo.ConvertTimeToUtc(local, zone);
	}
}
