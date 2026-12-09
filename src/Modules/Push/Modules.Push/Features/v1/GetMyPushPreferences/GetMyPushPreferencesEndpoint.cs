using FSH.Modules.Push.Contracts.v1;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace FSH.Modules.Push.Features.v1.GetMyPushPreferences;

public static class GetMyPushPreferencesEndpoint
{
    internal static RouteHandlerBuilder MapGetMyPushPreferencesEndpoint(this IEndpointRouteBuilder endpoints)
    {
        return endpoints.MapGet("/me/preferences",
                (IMediator mediator, CancellationToken ct) => mediator.Send(new GetMyPushPreferencesQuery(), ct))
            .WithName("GetMyPushPreferences")
            .WithSummary("Player: which pushes I want");
    }
}
