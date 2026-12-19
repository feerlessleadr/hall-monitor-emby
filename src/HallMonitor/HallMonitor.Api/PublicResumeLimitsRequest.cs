using MediaBrowser.Model.Services;

namespace HallMonitor.Api;

[Route("/HallMonitor/Public/ResumeLimits", "POST", Summary = "Turns a user's limits back on after SuspendLimits. Does nothing when they were not switched off.")]
public class PublicResumeLimitsRequest : IReturnVoid, IReturn
{
	public string UserId { get; set; } = string.Empty;

	public string Source { get; set; } = string.Empty;

	public string Reason { get; set; } = string.Empty;
}
