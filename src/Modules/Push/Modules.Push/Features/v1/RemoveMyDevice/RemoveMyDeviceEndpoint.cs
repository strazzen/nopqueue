using FSH.Modules.Push.Contracts.v1;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace FSH.Modules.Push.Features.v1.RemoveMyDevice;

public static class RemoveMyDeviceEndpoint
{
    internal static RouteHandlerBuilder MapRemoveMyDeviceEndpoint(this IEndpointRouteBuilder endpoints)
    {
        return endpoints.MapPost("/me/devices/remove",
                async (RemoveMyDeviceCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(command, ct);
                    return Results.NoContent();
                })
            .WithName("RemoveMyDevice")
            .WithSummary("Player: stop pushes to this device (sign out)");
    }
}
