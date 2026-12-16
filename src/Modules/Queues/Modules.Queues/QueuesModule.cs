using Asp.Versioning;
using FSH.Framework.Persistence;
using FSH.Framework.Shared.Constants;
using FSH.Framework.Web.Modules;
using FSH.Modules.Queues.Contracts.Authorization;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Features.v1.Appointments;
using FSH.Modules.Queues.Features.v1.Desk;
using FSH.Modules.Queues.Features.v1.Devices;
using FSH.Modules.Queues.Features.v1.Setup;
using FSH.Modules.Queues.Features.v1.Stats;
using FSH.Modules.Queues.Features.v1.Visitor;
using FSH.Modules.Queues.Features.v1.Web;
using FSH.Modules.Queues.Jobs;
using FSH.Modules.Queues.Realtime;
using FSH.Modules.Queues.Services;
using Hangfire;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Microsoft.Extensions.Hosting;

[assembly: FshModule(typeof(FSH.Modules.Queues.QueuesModule), 710)]

namespace FSH.Modules.Queues;

/// <summary>
/// NopQueue: sites, services (queues), counters, tickets, waiting-room boards and kiosks. Data is
/// platform-wide (IGlobalEntity): company staff act on their tenant, visitors (shared tenant) on
/// their own tickets, devices with their pairing token.
/// </summary>
public sealed class QueuesModule : IModule
{
    public void ConfigureServices(IHostApplicationBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);

        PermissionConstants.Register(QueuesPermissions.All);

        builder.Services.TryAddSingleton(TimeProvider.System);
        builder.Services.AddHeroDbContext<QueuesDbContext>();
        builder.Services.AddScoped<IDbInitializer, QueuesDbInitializer>();
        builder.Services.AddScoped<QueuesAccess>();
        builder.Services.AddScoped<FSH.Modules.Visitors.Contracts.IVisitorDataEraser, QueuesVisitorEraser>();
        builder.Services.AddScoped<QueuesNotifier>();
        builder.Services.AddScoped<QueueEngine>();
        builder.Services.AddScoped<AppointmentBook>();
        builder.Services.AddScoped<VisitorBooking>();
        builder.Services.AddScoped<DeviceAuth>();
        builder.Services.AddScoped<CompanyDirectory>();
        builder.Services.AddScoped<QueuesNightlyJob>();

        builder.Services.AddHealthChecks()
            .AddDbContextCheck<QueuesDbContext>(name: "db:queues", failureStatus: HealthStatus.Unhealthy);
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
            .MapGroup("api/v{version:apiVersion}/queues")
            .WithTags("Queues")
            .WithApiVersionSet(versionSet)
            .RequireAuthorization();

        // Setup
        group.MapListSitesEndpoint();
        group.MapCreateSiteEndpoint();
        group.MapUpdateSiteEndpoint();
        group.MapSetSiteQrEndpoint();
        group.MapIssueSiteQrCodeEndpoint();
        group.MapListServicesEndpoint();
        group.MapCreateServiceEndpoint();
        group.MapUpdateServiceEndpoint();
        group.MapSetServiceHoursEndpoint();
        group.MapListCountersEndpoint();
        group.MapCreateCounterEndpoint();
        group.MapUpdateCounterEndpoint();
        group.MapGetQueueSettingsEndpoint();
        group.MapUpdateQueueSettingsEndpoint();

        // Desk
        group.MapOpenCounterEndpoint();
        group.MapCloseCounterEndpoint();
        group.MapGetCounterBoardEndpoint();
        group.MapCallNextTicketEndpoint();
        group.MapCallTicketEndpoint();
        group.MapApplyTicketActionEndpoint();
        group.MapTransferTicketEndpoint();
        group.MapSetTicketPriorityEndpoint();
        group.MapIssueDeskTicketEndpoint();
        group.MapCallNextAtCounterEndpoint();
        group.MapCallAgainAtCounterEndpoint();

        // Call buttons: managed by the staff, pressed anonymously with the secret in the URL.
        group.MapListCounterButtonsEndpoint();
        group.MapCreateCounterButtonEndpoint();
        group.MapRenewCounterButtonTokenEndpoint();
        group.MapDeleteCounterButtonEndpoint();
        group.MapCallFromButtonEndpoint();

        // Devices: the device side is anonymous (token header), the staff side needs permissions.
        group.MapRegisterDeviceEndpoint();
        group.MapGetDeviceStatusEndpoint();
        group.MapGetBoardStateEndpoint();
        group.MapGetKioskServicesEndpoint();
        group.MapIssueKioskTicketEndpoint();
        group.MapPairDeviceEndpoint();
        group.MapListDevicesEndpoint();
        group.MapUpdateDeviceEndpoint();
        group.MapRevokeDeviceEndpoint();

        // Visitor app (shared visitors tenant)
        group.MapSearchVisitorSitesEndpoint();
        group.MapGetVisitorSiteEndpoint();
        group.MapIssueMyTicketEndpoint();
        group.MapListMyTicketsEndpoint();
        group.MapGetMyTicketEndpoint();
        group.MapCancelMyTicketEndpoint();

        // Appointments: types and agendas (setup), the day's list and bookings (staff), the app, the kiosk.
        group.MapListAppointmentTypesEndpoint();
        group.MapCreateAppointmentTypeEndpoint();
        group.MapUpdateAppointmentTypeEndpoint();
        group.MapGetCounterAgendaEndpoint();
        group.MapSetCounterAgendaEndpoint();
        group.MapCreateAgendaBlockEndpoint();
        group.MapDeleteAgendaBlockEndpoint();
        group.MapListSiteAppointmentsEndpoint();
        group.MapGetStaffAvailabilityEndpoint();
        group.MapBookStaffAppointmentEndpoint();
        group.MapCancelStaffAppointmentEndpoint();
        group.MapListBookableTypesEndpoint();
        group.MapGetMyAvailabilityEndpoint();
        group.MapBookMyAppointmentEndpoint();
        group.MapListMyAppointmentsEndpoint();
        group.MapCancelMyAppointmentEndpoint();
        group.MapCheckInMyAppointmentEndpoint();
        group.MapCheckInKioskAppointmentEndpoint();

        // Stats
        group.MapGetQueueStatsEndpoint();

        // QR page (anonymous: the printed QR code of the site)
        group.MapGetWebSiteEndpoint();
        group.MapIssueWebTicketEndpoint();
        group.MapGetWebTicketEndpoint();

        endpoints.MapHub<BoardHub>(BoardHub.Path).AllowAnonymous();

        var jobManager = endpoints.ServiceProvider.GetService<IRecurringJobManager>();
        jobManager?.AddOrUpdate<QueuesNightlyJob>(
            QueuesNightlyJob.JobId,
            j => j.RunAsync(CancellationToken.None),
            "5 * * * *", // hourly: closes each site's day after its local midnight
            new RecurringJobOptions { TimeZone = TimeZoneInfo.Utc });
    }
}
