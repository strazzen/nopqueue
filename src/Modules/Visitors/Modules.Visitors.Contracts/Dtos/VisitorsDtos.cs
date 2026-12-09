namespace FSH.Modules.Visitors.Contracts.Dtos;

public sealed record VisitorProfileDto(
    Guid UserId,
    string FirstName,
    string LastName,
    string Phone,
    string? Email,
    DateOnly? BirthDate);

/// <summary>What a company sees of a visitor (from the first ticket or appointment with it).</summary>
public sealed record VisitorCardDto(
    Guid UserId,
    string FirstName,
    string LastName,
    string Phone,
    string? Email,
    DateOnly? BirthDate,
    DateTime FirstSeenUtc,
    DateTime LastSeenUtc);

/// <summary>A company that sees my data, since when.</summary>
public sealed record MyCompanyDto(string CompanyId, string CompanyName, DateTime FirstSeenUtc, DateTime LastSeenUtc);

/// <summary>Deleted, or wrong password / link.</summary>
public sealed record AccountDeletionResultDto(bool Deleted, bool InvalidCredentials);
