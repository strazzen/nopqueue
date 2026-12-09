using FSH.Modules.Push.Contracts.v1;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace FSH.Modules.Push.Features.v1.RegisterMyDevice;

public static class RegisterMyDeviceEndpoint
{
    internal static RouteHandlerBuilder MapRegisterMyDeviceEndpoint(this IEndpointRouteBuilder endpoints)
    {
        return endpoints.MapPut("/me/devices",
                async (RegisterMyDeviceCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(command, ct);
                    return Results.NoContent();
                })
            .WithName("RegisterMyDevice")
            .WithSummary("Player: register this device for pushes (token, platform, language)");
    }
}
