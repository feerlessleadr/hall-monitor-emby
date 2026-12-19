using MediaBrowser.Controller.Net;
using MediaBrowser.Model.Services;

namespace HallMonitor.Services;

[Authenticated(Roles = "Admin")]
[Route("/HallMonitor/SuspendLimits", "POST", Summary = "Switches a user's amount limits off until the user's next daily reset time.")]
public class SuspendLimitsRequest : IReturnVoid, IReturn
{
	public string UserId { get; set; } = string.Empty;

	public string Reason { get; set; } = string.Empty;
}
