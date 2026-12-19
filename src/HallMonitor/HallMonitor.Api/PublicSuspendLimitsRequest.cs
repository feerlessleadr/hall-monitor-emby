using MediaBrowser.Model.Services;

namespace HallMonitor.Api;

[Route("/HallMonitor/Public/SuspendLimits", "POST", Summary = "Switches a user's amount limits (daily, weekly, monthly, yearly) off until the user's next daily reset time. Time windows and time-outs still apply.")]
public class PublicSuspendLimitsRequest : IReturnVoid, IReturn
{
	public string UserId { get; set; } = string.Empty;

	/// <summary>Optional: where this came from (app, plugin, homeassistant). Recorded in the event log.</summary>
	public string Source { get; set; } = string.Empty;

	/// <summary>Optional: a short reason. Recorded in the event log.</summary>
	public string Reason { get; set; } = string.Empty;
}
