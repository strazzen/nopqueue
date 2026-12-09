using Asp.Versioning;
using FSH.Framework.Persistence;
using FSH.Framework.Shared.Constants;
using FSH.Framework.Web.Modules;
using FSH.Modules.Visitors.Contracts.Authorization;
using FSH.Modules.Visitors.Data;
using FSH.Modules.Visitors.Features.v1.Company;
using FSH.Modules.Visitors.Features.v1.Self;
using FSH.Modules.Visitors.Services;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Microsoft.Extensions.Hosting;

[assembly: FshModule(typeof(FSH.Modules.Visitors.VisitorsModule), 660)]

namespace FSH.Modules.Visitors;

/// <summary>
/// NopQueue: the people who use the queues. One account each in the shared visitors tenant;
/// a company sees a visitor from the first ticket or appointment the visitor takes with it.
/// </summary>
public sealed class VisitorsModule : IModule
{
    public void ConfigureServices(IHostApplicationBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);

        PermissionConstants.Register(VisitorsPermissions.All);

        builder.Services.TryAddSingleton(TimeProvider.System);
        builder.Services.AddHeroDbContext<VisitorsDbContext>();
        builder.Services.AddScoped<IDbInitializer, VisitorsDbInitializer>();
        builder.Services.AddScoped<VisitorsAccess>();
        builder.Services.AddScoped<VisitorAccountEraser>();
        builder.Services.AddScoped<CompanyNames>();

        builder.Services.AddHealthChecks()
            .AddDbContextCheck<VisitorsDbContext>(name: "db:visitors", failureStatus: HealthStatus.Unhealthy);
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
            .MapGroup("api/v{version:apiVersion}/visitors")
            .WithTags("Visitors")
            .WithApiVersionSet(versionSet)
            .RequireAuthorization();

        group.MapGetMyProfileEndpoint();
        group.MapUpsertMyProfileEndpoint();
        group.MapListMyCompaniesEndpoint();
        group.MapDeleteMyAccountEndpoint();
        group.MapRequestAccountDeletionEndpoint();
        group.MapConfirmAccountDeletionEndpoint();

        group.MapSearchCompanyVisitorsEndpoint();
        group.MapGetCompanyVisitorEndpoint();
    }
}
