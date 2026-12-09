using FSH.Modules.Push.Contracts.v1;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace FSH.Modules.Push.Features.v1.UpdateMyPushPreferences;

public static class UpdateMyPushPreferencesEndpoint
{
    internal static RouteHandlerBuilder MapUpdateMyPushPreferencesEndpoint(this IEndpointRouteBuilder endpoints)
    {
        return endpoints.MapPut("/me/preferences",
                async (UpdateMyPushPreferencesCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(command, ct);
                    return Results.NoContent();
                })
            .WithName("UpdateMyPushPreferences")
            .WithSummary("Player: choose which pushes I want");
    }
}
