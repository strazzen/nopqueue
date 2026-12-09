using FluentValidation;
using FSH.Framework.Core.Exceptions;
using FSH.Modules.Identity.Contracts.Services;
using FSH.Modules.Visitors.Contracts.Dtos;
using FSH.Modules.Visitors.Contracts.v1;
using FSH.Modules.Visitors.Data;
using FSH.Modules.Visitors.Domain;
using FSH.Modules.Visitors.Services;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;

namespace FSH.Modules.Visitors.Features.v1.Self;

public sealed class GetMyProfileQueryHandler(VisitorsDbContext db, VisitorsAccess access) : IQueryHandler<GetMyProfileQuery, VisitorProfileDto>
{
    public async ValueTask<VisitorProfileDto> Handle(GetMyProfileQuery query, CancellationToken cancellationToken)
    {
        Guid me = access.RequireVisitorUserId();
        VisitorProfile? profile = await db.Profiles.AsNoTracking().FirstOrDefaultAsync(p => p.Id == me, cancellationToken).ConfigureAwait(false);
        return profile?.ToDto() ?? throw new NotFoundException("Complete your profile first.");
    }
}

public sealed class UpsertMyProfileCommandHandler(VisitorsDbContext db, VisitorsAccess access, TimeProvider clock)
    : ICommandHandler<UpsertMyProfileCommand, VisitorProfileDto>
{
    public async ValueTask<VisitorProfileDto> Handle(UpsertMyProfileCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Guid me = access.RequireVisitorUserId();
        DateTime now = clock.GetUtcNow().UtcDateTime;
        VisitorProfile? profile = await db.Profiles.FirstOrDefaultAsync(p => p.Id == me, cancellationToken).ConfigureAwait(false);
        if (profile is null)
        {
            profile = VisitorProfile.Create(me, command.FirstName, command.LastName, command.Phone, access.VisitorEmail(), command.BirthDate, now);
            db.Profiles.Add(profile);
        }
        else
        {
            profile.Update(command.FirstName, command.LastName, command.Phone, access.VisitorEmail() ?? profile.Email, command.BirthDate, now);
        }
        await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        return profile.ToDto();
    }
}

public sealed class ListMyCompaniesQueryHandler(VisitorsDbContext db, VisitorsAccess access, CompanyNames names)
    : IQueryHandler<ListMyCompaniesQuery, IReadOnlyList<MyCompanyDto>>
{
    public async ValueTask<IReadOnlyList<MyCompanyDto>> Handle(ListMyCompaniesQuery query, CancellationToken cancellationToken)
    {
        Guid me = access.RequireVisitorUserId();
        List<CompanyLink> links = await db.CompanyLinks.AsNoTracking().Where(l => l.UserId == me)
            .OrderByDescending(l => l.LastSeenUtc).ToListAsync(cancellationToken).ConfigureAwait(false);
        Func<string, string> name = await names.LookupAsync().ConfigureAwait(false);
        return links.Select(l => new MyCompanyDto(l.CompanyId, name(l.CompanyId), l.FirstSeenUtc, l.LastSeenUtc)).ToList();
    }
}

public sealed class DeleteMyAccountCommandHandler(VisitorsAccess access, IPlayerAccountService accounts, VisitorAccountEraser eraser)
    : ICommandHandler<DeleteMyAccountCommand, AccountDeletionResultDto>
{
    public async ValueTask<AccountDeletionResultDto> Handle(DeleteMyAccountCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        Guid me = access.RequireVisitorUserId();
        if (!await accounts.CheckPasswordAsync(me, command.Password, cancellationToken).ConfigureAwait(false))
        {
            return new AccountDeletionResultDto(false, true);
        }
        return await eraser.EraseAsync(me, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class RequestAccountDeletionCommandHandler(IPlayerAccountService accounts, IConfiguration configuration)
    : ICommandHandler<RequestAccountDeletionCommand, Unit>
{
    public async ValueTask<Unit> Handle(RequestAccountDeletionCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        // From the configuration, never from the request: the link goes out in an email.
        string pageUrl = configuration["AccountDeletion:PageUrl"]
            ?? throw new InvalidOperationException("AccountDeletion:PageUrl is not configured.");
        await accounts.SendDeletionLinkAsync(command.Email, pageUrl, cancellationToken).ConfigureAwait(false);
        return Unit.Value;
    }
}

public sealed class ConfirmAccountDeletionCommandHandler(IPlayerAccountService accounts, VisitorAccountEraser eraser)
    : ICommandHandler<ConfirmAccountDeletionCommand, AccountDeletionResultDto>
{
    public async ValueTask<AccountDeletionResultDto> Handle(ConfirmAccountDeletionCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        PlayerAccountRef? account = await accounts.FindByDeletionTokenAsync(command.Email, command.Token, cancellationToken).ConfigureAwait(false);
        return account is null
            ? new AccountDeletionResultDto(false, true)
            : await eraser.EraseAsync(account.UserId, cancellationToken).ConfigureAwait(false);
    }
}

public sealed class UpsertMyProfileCommandValidator : AbstractValidator<UpsertMyProfileCommand>
{
    public UpsertMyProfileCommandValidator()
    {
        RuleFor(x => x.FirstName).NotEmpty().MaximumLength(VisitorProfile.MaxNameLength);
        RuleFor(x => x.LastName).NotEmpty().MaximumLength(VisitorProfile.MaxNameLength);
        RuleFor(x => x.Phone).NotEmpty().MaximumLength(VisitorProfile.MaxPhoneLength).Matches(@"^\+?[0-9 ]{6,}$")
            .WithMessage("Enter a valid phone number.");
        RuleFor(x => x.BirthDate).Must(d => d is null || (d.Value.Year >= 1900 && d.Value <= DateOnly.FromDateTime(DateTime.UtcNow)))
            .WithMessage("Enter a valid birth date.");
    }
}

public sealed class DeleteMyAccountCommandValidator : AbstractValidator<DeleteMyAccountCommand>
{
    public DeleteMyAccountCommandValidator() => RuleFor(x => x.Password).NotEmpty();
}

public sealed class RequestAccountDeletionCommandValidator : AbstractValidator<RequestAccountDeletionCommand>
{
    public RequestAccountDeletionCommandValidator() => RuleFor(x => x.Email).NotEmpty().EmailAddress();
}

public sealed class ConfirmAccountDeletionCommandValidator : AbstractValidator<ConfirmAccountDeletionCommand>
{
    public ConfirmAccountDeletionCommandValidator()
    {
        RuleFor(x => x.Email).NotEmpty().EmailAddress();
        RuleFor(x => x.Token).NotEmpty();
    }
}

public static class GetMyProfileEndpoint
{
    internal static RouteHandlerBuilder MapGetMyProfileEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me", async (IMediator mediator, CancellationToken ct) => TypedResults.Ok(await mediator.Send(new GetMyProfileQuery(), ct)))
            .WithName("GetMyVisitorProfile")
            .WithSummary("Visitor: my profile (404 until completed)");
}

public static class UpsertMyProfileEndpoint
{
    internal static RouteHandlerBuilder MapUpsertMyProfileEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPut("/me", async (UpsertMyProfileCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("UpsertMyVisitorProfile")
            .WithSummary("Visitor: create or update my profile (name, surname, phone, birth date)");
}

public static class ListMyCompaniesEndpoint
{
    internal static RouteHandlerBuilder MapListMyCompaniesEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/me/companies", async (IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new ListMyCompaniesQuery(), ct)))
            .WithName("ListMyVisitorCompanies")
            .WithSummary("Visitor: the companies that see my data (since my first ticket or appointment with them)");
}

public static class DeleteMyAccountEndpoint
{
    internal static RouteHandlerBuilder MapDeleteMyAccountEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/me/delete-account", async (DeleteMyAccountCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("DeleteMyVisitorAccount")
            .WithSummary("Visitor: delete my account for good, confirming with the password")
            .RequireRateLimiting("auth");
}

public static class RequestAccountDeletionEndpoint
{
    internal static RouteHandlerBuilder MapRequestAccountDeletionEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/account-deletion/request", async (RequestAccountDeletionCommand command, IMediator mediator, CancellationToken ct) =>
                {
                    await mediator.Send(command, ct);
                    return Results.NoContent();
                })
            .WithName("RequestVisitorAccountDeletion")
            .WithSummary("Web page: email a visitor the link to delete the account (visitors tenant)")
            .AllowAnonymous()
            .RequireRateLimiting("auth");
}

public static class ConfirmAccountDeletionEndpoint
{
    internal static RouteHandlerBuilder MapConfirmAccountDeletionEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapPost("/account-deletion/confirm", async (ConfirmAccountDeletionCommand command, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(command, ct)))
            .WithName("ConfirmVisitorAccountDeletion")
            .WithSummary("Web page: delete the account with the emailed link (visitors tenant)")
            .AllowAnonymous()
            .RequireRateLimiting("auth");
}
