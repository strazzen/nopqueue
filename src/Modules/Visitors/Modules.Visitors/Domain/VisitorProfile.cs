using FSH.Framework.Core.Domain;

namespace FSH.Modules.Visitors.Domain;

/// <summary>The person behind a visitor account (id = the account id). Platform data, one per account.</summary>
public sealed class VisitorProfile : AggregateRoot<Guid>, IGlobalEntity
{
    public const int MaxNameLength = 80;
    public const int MaxPhoneLength = 30;
    public const int MaxEmailLength = 256;

    public string FirstName { get; private set; } = default!;
    public string LastName { get; private set; } = default!;
    public string Phone { get; private set; } = default!;
    public string? Email { get; private set; }
    public DateOnly? BirthDate { get; private set; }
    public DateTime CreatedAtUtc { get; private set; }
    public DateTime UpdatedAtUtc { get; private set; }

    private VisitorProfile() { }

    public static VisitorProfile Create(Guid userId, string firstName, string lastName, string phone, string? email,
        DateOnly? birthDate, DateTime nowUtc)
    {
        var profile = new VisitorProfile { Id = userId, CreatedAtUtc = nowUtc };
        profile.Update(firstName, lastName, phone, email, birthDate, nowUtc);
        return profile;
    }

    public void Update(string firstName, string lastName, string phone, string? email, DateOnly? birthDate, DateTime nowUtc)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(firstName);
        ArgumentException.ThrowIfNullOrWhiteSpace(lastName);
        ArgumentException.ThrowIfNullOrWhiteSpace(phone);
        FirstName = firstName.Trim();
        LastName = lastName.Trim();
        Phone = phone.Trim();
        Email = string.IsNullOrWhiteSpace(email) ? null : email.Trim().ToLowerInvariant();
        BirthDate = birthDate;
        UpdatedAtUtc = nowUtc;
    }
}

/// <summary>The company sees the visitor's data: born with the first ticket or appointment, kept until the account goes.</summary>
public sealed class CompanyLink : AggregateRoot<Guid>, IGlobalEntity
{
    public Guid UserId { get; private set; }
    public string CompanyId { get; private set; } = default!;
    public DateTime FirstSeenUtc { get; private set; }
    public DateTime LastSeenUtc { get; private set; }

    private CompanyLink() { }

    public static CompanyLink Create(Guid userId, string companyId, DateTime nowUtc)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(companyId);
        return new CompanyLink { Id = Guid.CreateVersion7(), UserId = userId, CompanyId = companyId, FirstSeenUtc = nowUtc, LastSeenUtc = nowUtc };
    }

    public void Seen(DateTime nowUtc) => LastSeenUtc = nowUtc;
}
