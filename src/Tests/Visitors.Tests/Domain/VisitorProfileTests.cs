using FSH.Modules.Visitors.Domain;
using FSH.Modules.Visitors.Features.v1.Internal;
using FSH.Modules.Visitors.Features.v1.Self;
using FSH.Modules.Visitors.Contracts.v1;
using FSH.Modules.Visitors.Services;
using Shouldly;
using Xunit;

namespace Visitors.Tests.Domain;

public sealed class VisitorProfileTests
{
    private static readonly DateTime Now = new(2026, 12, 7, 10, 0, 0, DateTimeKind.Utc);

    [Fact]
    public void Create_TrimsAndLowercasesEmail()
    {
        Guid id = Guid.NewGuid();
        var p = VisitorProfile.Create(id, " Mario ", " Rossi ", " +39 333 1234567 ", " Mario.Rossi@Example.COM ", new DateOnly(1980, 5, 1), Now);
        p.Id.ShouldBe(id);
        p.FirstName.ShouldBe("Mario");
        p.LastName.ShouldBe("Rossi");
        p.Phone.ShouldBe("+39 333 1234567");
        p.Email.ShouldBe("mario.rossi@example.com");
        p.CreatedAtUtc.ShouldBe(Now);
    }

    [Fact]
    public void Update_RequiresNames()
    {
        var p = VisitorProfile.Create(Guid.NewGuid(), "Mario", "Rossi", "3331234567", null, null, Now);
        Should.Throw<ArgumentException>(() => p.Update(" ", "Rossi", "3331234567", null, null, Now));
        p.Email.ShouldBeNull();
    }

    [Fact]
    public void CompanyLink_SeenMovesOnlyLastSeen()
    {
        var link = CompanyLink.Create(Guid.NewGuid(), "acme", Now);
        link.Seen(Now.AddDays(3));
        link.FirstSeenUtc.ShouldBe(Now);
        link.LastSeenUtc.ShouldBe(Now.AddDays(3));
    }

    [Theory]
    [InlineData("acme", true)]
    [InlineData("visitors", false)]
    [InlineData("VISITORS", false)]
    [InlineData("root", false)]
    [InlineData("", false)]
    public void IsCompany_ExcludesVisitorsAndRoot(string tenant, bool expected) =>
        VisitorsAccess.IsCompany(tenant).ShouldBe(expected);

    [Fact]
    public void ProfileValidator_RejectsBadPhoneAndFutureBirthDate()
    {
        var v = new UpsertMyProfileCommandValidator();
        v.Validate(new UpsertMyProfileCommand("Mario", "Rossi", "+39 333 1234567", new DateOnly(1980, 1, 1))).IsValid.ShouldBeTrue();
        v.Validate(new UpsertMyProfileCommand("Mario", "Rossi", "abc", null)).IsValid.ShouldBeFalse();
        v.Validate(new UpsertMyProfileCommand("Mario", "Rossi", "3331234567", DateOnly.FromDateTime(DateTime.UtcNow).AddDays(2))).IsValid.ShouldBeFalse();
    }

    [Fact]
    public void LinkValidator_RejectsVisitorsTenant()
    {
        var v = new LinkVisitorToCompanyCommandValidator();
        v.Validate(new LinkVisitorToCompanyCommand(Guid.NewGuid(), "acme")).IsValid.ShouldBeTrue();
        v.Validate(new LinkVisitorToCompanyCommand(Guid.NewGuid(), "visitors")).IsValid.ShouldBeFalse();
    }
}
