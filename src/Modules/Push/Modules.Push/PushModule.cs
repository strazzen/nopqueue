using Asp.Versioning;
using FSH.Framework.Persistence;
using FSH.Framework.Web.Modules;
using FSH.Modules.Push.Data;
using FSH.Modules.Push.Features.v1.GetMyPushPreferences;
using FSH.Modules.Push.Features.v1.RegisterMyDevice;
using FSH.Modules.Push.Features.v1.RemoveMyDevice;
using FSH.Modules.Push.Features.v1.UpdateMyPushPreferences;
using FSH.Modules.Push.Services;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Microsoft.Extensions.Hosting;

[assembly: FshModule(typeof(FSH.Modules.Push.PushModule), 690)]

namespace FSH.Modules.Push;

/// <summary>
/// NopQueue: push notifications to the players app (Firebase Cloud Messaging). Players register their devices
/// and choose categories; other modules ask to push through <c>SendPushCommand</c> (Contracts). Without
/// Firebase credentials pushes are only logged.
/// </summary>
public sealed class PushModule : IModule
{
    public void ConfigureServices(IHostApplicationBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);

        builder.Services.AddHeroDbContext<PushDbContext>();
        builder.Services.AddScoped<IDbInitializer, PushDbInitializer>();
        builder.Services.AddScoped<PushAccess>();
        builder.Services.AddScoped<FSH.Modules.Visitors.Contracts.IVisitorDataEraser, PushPlayerEraser>();
        builder.Services.AddSingleton<IPushSender, PushSender>();
        builder.Services.AddScoped<PushDispatchJob>();

        builder.Services.AddHealthChecks()
            .AddDbContextCheck<PushDbContext>(name: "db:push", failureStatus: HealthStatus.Unhealthy);
    }

    public void ConfigureMiddleware(IApplicationBuilder app)
    {
        // No custom middleware needed
    }

    public void MapEndpoints(IEndpointRouteBuilder endpoints)
    {
        ArgumentNullException.ThrowIfNull(endpoints);

        var versionSet = endpoints.NewApiVersionSet()
            .HasApiVersion(new ApiVersion(1))
            .ReportApiVersions()
            .Build();

        var group = endpoints
            .MapGroup("api/v{version:apiVersion}/push")
            .WithTags("Push")
            .WithApiVersionSet(versionSet)
            .RequireAuthorization();

        group.MapRegisterMyDeviceEndpoint();
        group.MapRemoveMyDeviceEndpoint();
        group.MapGetMyPushPreferencesEndpoint();
        group.MapUpdateMyPushPreferencesEndpoint();
    }
}
