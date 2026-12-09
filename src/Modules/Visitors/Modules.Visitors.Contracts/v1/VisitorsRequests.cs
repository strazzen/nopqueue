using FSH.Framework.Shared.Persistence;
using FSH.Modules.Visitors.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Visitors.Contracts.v1;

// Visitor self-service (visitors tenant).

/// <summary>My profile; 404 until I complete it.</summary>
public sealed record GetMyProfileQuery : IQuery<VisitorProfileDto>;

/// <summary>Creates or updates my profile (the email is the account's).</summary>
public sealed record UpsertMyProfileCommand(string FirstName, string LastName, string Phone, DateOnly? BirthDate) : ICommand<VisitorProfileDto>;

/// <summary>The companies that see my data because I took a ticket or an appointment with them.</summary>
public sealed record ListMyCompaniesQuery : IQuery<IReadOnlyList<MyCompanyDto>>;

/// <summary>The signed-in visitor deletes the account, confirming with the password.</summary>
public sealed record DeleteMyAccountCommand(string Password) : ICommand<AccountDeletionResultDto>;

/// <summary>From the web page: emails a confirmation link. Same answer whether or not the account exists.</summary>
public sealed record RequestAccountDeletionCommand(string Email) : ICommand<Unit>;

/// <summary>From the web page: deletes the account with the link of the email.</summary>
public sealed record ConfirmAccountDeletionCommand(string Email, string Token) : ICommand<AccountDeletionResultDto>;

// Company staff.

/// <summary>Visitors of my company (first ticket or appointment with it), newest first.</summary>
/// <param name="Search">Matches first name, last name, phone or email (words in any order).</param>
/// <param name="PageNumber">Page number.</param>
/// <param name="PageSize">Page size.</param>
public sealed record SearchCompanyVisitorsQuery(string? Search = null, int PageNumber = 1, int PageSize = 20)
    : IQuery<PagedResponse<VisitorCardDto>>;

public sealed record GetCompanyVisitorQuery(Guid UserId) : IQuery<VisitorCardDto>;

// Internal (other modules, no endpoint).

/// <summary>
/// The visitor takes a ticket or an appointment with the company: from now on the company sees the
/// visitor's data. 409 <c>visitors.profile.required</c> until the visitor completes the profile.
/// </summary>
public sealed record LinkVisitorToCompanyCommand(Guid UserId, string CompanyId) : ICommand<Unit>;

/// <summary>Cards of the given visitors as the company sees them (only visitors linked to it).</summary>
public sealed record GetCompanyVisitorCardsQuery(string CompanyId, IReadOnlyCollection<Guid> UserIds)
    : IQuery<IReadOnlyDictionary<Guid, VisitorCardDto>>;
