using FSH.Modules.Queues.Contracts.Dtos;
using FSH.Modules.Queues.Domain;

namespace Queues.Tests;

public sealed class CallButtonTests
{
    private static readonly DateTime Now = new(2026, 12, 15, 9, 0, 0, DateTimeKind.Utc);

    private static Counter NewRoom() =>
        Counter.Create("acme", Guid.NewGuid(), "Ambulatorio 1", CounterKind.Room, 1, [Guid.NewGuid()]);

    [Fact]
    public void A_button_belongs_to_the_counter_and_stores_only_the_hash()
    {
        Counter room = NewRoom();
        (CounterButton button, string token) = CounterButton.Create(room, "  Pulsante dott. Rossi ", Now);
        button.TenantId.ShouldBe("acme");
        button.SiteId.ShouldBe(room.SiteId);
        button.CounterId.ShouldBe(room.Id);
        button.Name.ShouldBe("Pulsante dott. Rossi");
        button.TokenHash.ShouldBe(Device.HashToken(token));
        button.TokenHash.ShouldNotContain(token);
        button.LastPressedAtUtc.ShouldBeNull();
    }

    [Fact]
    public void The_secret_is_url_safe_and_long()
    {
        for (int i = 0; i < 50; i++)
        {
            string token = CounterButton.NewToken();
            token.Length.ShouldBe(32);
            token.ShouldNotContain("+");
            token.ShouldNotContain("/");
            token.ShouldNotContain("=");
        }
    }

    [Fact]
    public void A_new_link_invalidates_the_old_one()
    {
        (CounterButton button, string old) = CounterButton.Create(NewRoom(), "Pulsante", Now);
        string renewed = button.RenewToken();
        renewed.ShouldNotBe(old);
        button.TokenHash.ShouldBe(Device.HashToken(renewed));
        button.TokenHash.ShouldNotBe(Device.HashToken(old));
    }

    [Theory]
    [InlineData(null, false)]
    [InlineData(-1.0, true)]      // a press 1 s after the previous: bounce or retry
    [InlineData(-2.9, true)]
    [InlineData(-3.0, false)]
    [InlineData(-60.0, false)]
    [InlineData(5.0, false)]      // previous press "in the future" (clock moved): never block
    public void Presses_too_close_together_are_ignored(double? previousSecondsAgo, bool debounced)
    {
        DateTime? previous = previousSecondsAgo is null ? null : Now.AddSeconds(previousSecondsAgo.Value);
        CounterButton.IsDebounced(previous, Now).ShouldBe(debounced);
    }

    [Fact]
    public void A_button_needs_a_name()
    {
        Should.Throw<ArgumentException>(() => CounterButton.Create(NewRoom(), " ", Now));
    }
}
