using FluentValidation;
using FSH.Framework.Shared.Identity.Authorization;
using FSH.Modules.Queues.Contracts.Authorization;
using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Contracts.v1;
using FSH.Modules.Queues.Data;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Queues.Services;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Queues.Features.v1.Setup;

public sealed class ListSitesQueryHandler(QueuesDbContext db, QueuesAccess access) : IQueryHandler<ListSitesQuery, IReadOnlyList<SiteDto>>
{
    public async ValueTask<IReadOnlyList<SiteDto>> Handle(ListSitesQuery query, CancellationToken cancellationToken)
    {
        string company = access.RequireCompanyId();
        List<Site> sites = await db.Sites.AsNoTracking().Where(s => s.TenantId == company)
            .OrderBy(s => s.Name).ToListAsync(cancellationToken).ConfigureAwait(false);
        return sites.Select(s => s.ToDto()).ToList();
    }
}

public sealed class CreateSiteCommandHandler(QueuesDbContext db, QueuesAccess access) : ICommandHandler<CreateSiteCommand, Guid>
{
    public async ValueTask<Guid> Handle(CreateSiteCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        var site = Site.Create(company, command.Name, command.Address, command.City, command.Latitude, command.Longitude,
            command.TimeZoneId, command.RemoteRadiusKm);
        db.Sites.Add(site);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return site.Id;
    }
}

public sealed class UpdateSiteCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<UpdateSiteCommand, Unit>
{
    public async ValueTask<Unit> Handle(UpdateSiteCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Site site = await engine.RequireSiteAsync(access.RequireCompanyId(), command.SiteId, cancellationToken).ConfigureAwait(false);
        site.Update(command.Name, command.Address, command.City, command.Latitude, command.Longitude,
            command.TimeZoneId, command.RemoteRadiusKm, command.IsActive);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

public sealed class SetSiteQrCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<SetSiteQrCommand, SiteDto>
{
    public async ValueTask<SiteDto> Handle(SetSiteQrCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Site site = await engine.RequireSiteAsync(access.RequireCompanyId(), command.SiteId, cancellationToken).ConfigureAwait(false);
        if (command.Enabled) site.EnableQr();
        else site.DisableQr();
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return site.ToDto();
    }
}

public sealed class IssueSiteQrCodeCommandHandler(QueueEngine engine, QueuesDbContext db, QueuesAccess access) : ICommandHandler<IssueSiteQrCodeCommand, SiteDto>
{
    public async ValueTask<SiteDto> Handle(IssueSiteQrCodeCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Site site = await engine.RequireSiteAsync(access.RequireCompanyId(), command.SiteId, cancellationToken).ConfigureAwait(false);
        site.RenewQr();
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return site.ToDto();
    }
}

public sealed class SetSiteQrCommandValidator : AbstractValidator<SetSiteQrCommand>
{
    public SetSiteQrCommandValidator() => RuleFor(x => x.SiteId).NotEmpty();
}

public sealed class IssueSiteQrCodeCommandValidator : AbstractValidator<IssueSiteQrCodeCommand>
{
    public IssueSiteQrCodeCommandValidator() => RuleFor(x => x.SiteId).NotEmpty();
}

public sealed class CreateSiteCommandValidator : AbstractValidator<CreateSiteCommand>
{
    public CreateSiteCommandValidator()
    {
        RuleFor(x => x.Name).NotEmpty().MaximumLength(Site.MaxNameLength);
        RuleFor(x => x.Address).MaximumLength(Site.MaxAddressLength);
        RuleFor(x => x.City).MaximumLength(Site.MaxCityLength);
        RuleFor(x => x.Latitude).MustBeLatitude();
        RuleFor(x => x.Longitude).MustBeLongitude();
        RuleFor(x => x).Must(x => (x.Latitude is null) == (x.Longitude is null)).WithMessage("Latitude and longitude go together.");
        RuleFor(x => x.TimeZoneId).MustBeTimeZone();
        RuleFor(x => x.RemoteRadiusKm).InclusiveBetween(0.1, Site.MaxRemoteRadiusKm);
        RuleFor(x => x).Must(x => x.RemoteRadiusKm is null || x.Latitude is not null).WithMessage("A remote radius needs the site position.");
    }
}

public sealed class UpdateSiteCommandValidator : AbstractValidator<UpdateSiteCommand>
{
    public UpdateSiteCommandValidator()
    {
        RuleFor(x => x.SiteId).NotEmpty();
        RuleFor(x => x.Name).NotEmpty().MaximumLength(Site.MaxNameLength);
        RuleFor(x => x.Address).MaximumLength(Site.MaxAddressLength);
        RuleFor(x => x.City).MaximumLength(Site.MaxCityLength);
        RuleFor(x => x.Latitude).MustBeLatitude();
        RuleFor(x => x.Longitude).MustBeLongitude();
        RuleFor(x => x).Must(x => (x.Latitude is null) == (x.Longitude is null)).WithMessage("Latitude and longitude go together.");
        RuleFor(x => x.TimeZoneId).MustBeTimeZone();
        RuleFor(x => x.RemoteRadiusKm).InclusiveBetween(0.1, Site.MaxRemoteRadiusKm);
        RuleFor(x => x).Must(x => x.RemoteRadiusKm is null || x.Latitude is not null).WithMessage("A remote radius needs the site position.");
    }
}

public static class ListSitesEndpoint
{
    internal static RouteHandlerBuilder MapListSitesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/sites", async (IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListSitesQuery(), ct)))
            .WithName("ListQueueSites")
            .WithSummary("Company: the sites")
            .RequirePermission(QueuesPermissions.Setup.View);
}

public static class CreateSiteEndpoint
{
    internal static RouteHandlerBuilder MapCreateSiteEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/sites", async (CreateSiteCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("CreateQueueSite")
            .WithSummary("Company: add a site")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class UpdateSiteEndpoint
{
    internal static RouteHandlerBuilder MapUpdateSiteEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/sites/{siteId:guid}", async (Guid siteId, UpdateSiteCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(command);
                    await mediator.Send(command with { SiteId = siteId }, ct);
                    return Results.NoContent();
                })
            .WithName("UpdateQueueSite")
            .WithSummary("Company: change a site")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class SetSiteQrEndpoint
{
    internal static RouteHandlerBuilder MapSetSiteQrEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/sites/{siteId:guid}/qr", async (Guid siteId, SetSiteQrCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    ArgumentNullException.ThrowIfNull(command);
                    return TypedResults.Ok(await mediator.Send(command with { SiteId = siteId }, ct));
                })
            .WithName("SetQueueSiteQr")
            .WithSummary("Company: switch the site's QR code (numbers from the web page) on or off")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}

public static class IssueSiteQrCodeEndpoint
{
    internal static RouteHandlerBuilder MapIssueSiteQrCodeEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/sites/{siteId:guid}/qr/new-code", async (Guid siteId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new IssueSiteQrCodeCommand(siteId), ct)))
            .WithName("IssueQueueSiteQrCode")
            .WithSummary("Company: a new QR code for the site (the printed posters must be replaced)")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}
