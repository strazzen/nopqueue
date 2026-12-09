using FSH.Modules.Push.Contracts;
using FSH.Modules.Push.Contracts.Dtos;
using FSH.Modules.Push.Domain;
using FSH.Modules.Push.Services;

namespace Push.Tests;

public sealed class PushTextsTests
{
    private static readonly Dictionary<string, string> Match = new()
    {
        ["court"] = "Centrale",
        ["club"] = "Acme Corp",
        ["date"] = "2026-10-15",
        ["time"] = "09:30",
        ["name"] = "Lucia Bianchi",
        ["count"] = "3",
    };

    [Fact]
    public void Renders_In_Italian_With_The_Date_In_Italian()
    {
        var (title, body) = PushTexts.Render(PushTemplates.MatchJoined, "it", Match);
        title.ShouldBe("Partita Centrale · gio 15 ott 09:30");
        body.ShouldBe("Lucia Bianchi si è unito alla partita (3/4)");
    }

    [Fact]
    public void Renders_In_English()
    {
        var (title, body) = PushTexts.Render(PushTemplates.MatchReminder, "en", Match);
        title.ShouldBe("Playing soon");
        body.ShouldBe("Centrale · Thu 15 Oct 09:30 · Acme Corp");
    }

    [Fact]
    public void Long_Texts_Are_Cut()
    {
        var (_, body) = PushTexts.Render(PushTemplates.MessageDirect, "it", new Dictionary<string, string>
        {
            ["name"] = "Mario",
            ["text"] = new string('x', 500),
        });
        body.Length.ShouldBe(PushTexts.MaxBodyLength + 1);
    }

    [Fact]
    public void Every_Template_Exists_In_Both_Languages()
    {
        string[] templates =
        [
            PushTemplates.MessageDirect, PushTemplates.MessageMatch, PushTemplates.MessageClub, PushTemplates.Announcement, PushTemplates.AnnouncementUpdated,
            PushTemplates.MatchJoined, PushTemplates.MatchLeft, PushTemplates.MatchFull, PushTemplates.MatchCancelled,
            PushTemplates.MatchAdded, PushTemplates.MatchReminder,
        ];
        foreach (string template in templates)
        {
            PushTexts.Render(template, "it", Match).Title.ShouldNotBeNullOrWhiteSpace();
            PushTexts.Render(template, "en", Match).Title.ShouldNotBeNullOrWhiteSpace();
        }
    }

    [Theory]
    [InlineData("en", "en")]
    [InlineData("en-US", "en")]
    [InlineData("it", "it")]
    [InlineData("de", "it")]
    [InlineData(null, "it")]
    public void Device_Language_Is_Italian_Or_English(string? language, string expected)
    {
        PushDevice.NormalizeLanguage(language).ShouldBe(expected);
    }

    [Fact]
    public void Preferences_Filter_By_Category()
    {
        PushPreferences p = PushPreferences.Create(Guid.NewGuid());
        p.Update(messages: false, announcements: true, matches: true, reminders: false);

        PushDispatchJob.Allows(p, PushCategory.Messages).ShouldBeFalse();
        PushDispatchJob.Allows(p, PushCategory.Announcements).ShouldBeTrue();
        PushDispatchJob.Allows(p, PushCategory.Matches).ShouldBeTrue();
        PushDispatchJob.Allows(p, PushCategory.Reminders).ShouldBeFalse();
    }
}
