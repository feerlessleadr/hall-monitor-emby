using MediaBrowser.Controller.Net;
using MediaBrowser.Model.Services;

namespace HallMonitor.Services;

[Authenticated(Roles = "Admin")]
[Route("/HallMonitor/ResumeLimits", "POST", Summary = "Turns a user's limits back on after SuspendLimits.")]
public class ResumeLimitsRequest : IReturnVoid, IReturn
{
	public string UserId { get; set; } = string.Empty;

	public string Reason { get; set; } = string.Empty;
}
