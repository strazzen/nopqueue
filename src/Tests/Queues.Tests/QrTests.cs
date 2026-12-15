using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;
using FSH.Modules.Queues.Features.v1.Web;

namespace Queues.Tests;

public sealed class QrTests
{
    private static Site NewSite(double? lat = 41.49, double? lon = 13.83) =>
        Site.Create("acme", "Poliambulatorio", null, null, lat, lon, "Europe/Rome", null);

    [Fact]
    public void Qr_needs_the_site_coordinates()
    {
        Site site = NewSite(null, null);
        Should.Throw<QueueRuleException>(site.EnableQr);
        site.QrEnabled.ShouldBeFalse();
        site.QrCode.ShouldBeNull();
    }

    [Fact]
    public void Switching_off_and_on_keeps_the_printed_code()
    {
        Site site = NewSite();
        site.EnableQr();
        string code = site.QrCode!;
        code.Length.ShouldBe(Site.QrCodeLength);
        code.ShouldNotContain("0");
        code.ShouldNotContain("O");
        code.ShouldNotContain("I");

        site.DisableQr();
        site.QrEnabled.ShouldBeFalse();
        site.EnableQr();
        site.QrCode.ShouldBe(code);
    }

    [Fact]
    public void A_new_code_replaces_the_old_one()
    {
        Site site = NewSite();
        site.EnableQr();
        string old = site.QrCode!;
        site.RenewQr();
        site.QrCode.ShouldNotBe(old);
        site.QrEnabled.ShouldBeTrue();
    }

    [Fact]
    public void Coordinates_cannot_be_removed_while_the_qr_is_on()
    {
        Site site = NewSite();
        site.EnableQr();
        Should.Throw<QueueRuleException>(() => site.Update("Poliambulatorio", null, null, null, null, "Europe/Rome", null, true));
        site.DisableQr();
        site.Update("Poliambulatorio", null, null, null, null, "Europe/Rome", null, true);
        site.Latitude.ShouldBeNull();
    }

    [Fact]
    public void Codes_are_read_ignoring_case_spaces_and_dashes()
    {
        Site.NormalizeQrCode("abcd-efgh jkmn pqrs").ShouldBe("ABCDEFGHJKMNPQRS");
        Site.NormalizeQrCode(null).ShouldBe(string.Empty);
    }

    [Theory]
    [InlineData(250, null, true)]
    [InlineData(350, null, false)]
    [InlineData(350, 80.0, true)]
    [InlineData(500, 5000.0, false)] // a very rough position widens the radius by 150 m at most
    [InlineData(440, 5000.0, true)]
    public void Phone_is_at_the_site_within_the_radius_plus_its_accuracy(double meters, double? accuracy, bool expected) =>
        IssueWebTicketCommandHandler.IsAtSite(meters, accuracy, 300).ShouldBe(expected);

    [Fact]
    public void Web_key_is_stored_only_as_its_hash()
    {
        QueueService service = QueueService.Create("acme", Guid.NewGuid(), "A", "Accettazione", null, 5, false, 0, allowQr: true);
        service.AllowQr.ShouldBeTrue();
        var ticket = Ticket.Issue("acme", service.SiteId, service, new DateOnly(2026, 12, 14), 1, TicketPriority.Normal,
            TicketSource.Qr, DateTime.UtcNow);
        string key = ticket.AttachWebKey();
        key.Length.ShouldBeGreaterThanOrEqualTo(40);
        ticket.WebKeyHash.ShouldBe(Device.HashToken(key));
        ticket.WebKeyHash.ShouldNotBe(key);
    }
}
