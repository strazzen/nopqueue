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

public sealed class GetQueueSettingsQueryHandler(QueueEngine engine, QueuesAccess access) : IQueryHandler<GetQueueSettingsQuery, QueueSettingsDto>
{
    public async ValueTask<QueueSettingsDto> Handle(GetQueueSettingsQuery query, CancellationToken cancellationToken) =>
        (await engine.GetSettingsAsync(access.RequireCompanyId(), cancellationToken).ConfigureAwait(false)).ToDto();
}

public sealed class UpdateQueueSettingsCommandHandler(QueuesDbContext db, QueuesAccess access) : ICommandHandler<UpdateQueueSettingsCommand, Unit>
{
    public async ValueTask<Unit> Handle(UpdateQueueSettingsCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        string company = access.RequireCompanyId();
        QueueSettings? settings = await db.Settings.FirstOrDefaultAsync(s => s.TenantId == company, cancellationToken).ConfigureAwait(false);
        if (settings is null)
        {
            settings = QueueSettings.CreateDefault(company);
            db.Settings.Add(settings);
        }
        settings.Update(command.PriorityBoostMinutes, command.BookingGraceMinutes, command.NearThreshold, command.RetentionDays,
            command.MaxBookingDaysAhead, command.CancelHoursBefore, command.CheckInEarlyMinutes, command.CheckInRadiusMeters);
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

public sealed class UpdateQueueSettingsCommandValidator : AbstractValidator<UpdateQueueSettingsCommand>
{
    public UpdateQueueSettingsCommandValidator()
    {
        RuleFor(x => x.PriorityBoostMinutes).InclusiveBetween(0, 240);
        RuleFor(x => x.BookingGraceMinutes).InclusiveBetween(0, 120);
        RuleFor(x => x.NearThreshold).InclusiveBetween(1, 20);
        RuleFor(x => x.RetentionDays).InclusiveBetween(30, 3650);
        RuleFor(x => x.MaxBookingDaysAhead).InclusiveBetween(1, 365);
        RuleFor(x => x.CancelHoursBefore).InclusiveBetween(0, 168);
        RuleFor(x => x.CheckInEarlyMinutes).InclusiveBetween(0, 240);
        RuleFor(x => x.CheckInRadiusMeters).InclusiveBetween(50, 5000);
    }
}

public static class GetQueueSettingsEndpoint
{
    internal static RouteHandlerBuilder MapGetQueueSettingsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/settings", async (IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetQueueSettingsQuery(), ct)))
            .WithName("GetQueueSettings")
            .WithSummary("Company: queue rules (priority boost, appointment grace and booking limits, near-turn alert, data retention)")
            .RequirePermission(QueuesPermissions.Setup.View);
}

public static class UpdateQueueSettingsEndpoint
{
    internal static RouteHandlerBuilder MapUpdateQueueSettingsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/settings", async (UpdateQueueSettingsCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(command, ct);
                    return Results.NoContent();
                })
            .WithName("UpdateQueueSettings")
            .WithSummary("Company: change the queue rules")
            .RequirePermission(QueuesPermissions.Setup.Manage);
}
