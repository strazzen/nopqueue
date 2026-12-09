using FSH.Modules.Identity.Contracts.v1.Users.ConfirmEmail;
using FSH.Modules.Identity.Services;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace FSH.Modules.Identity.Features.v1.Users.ConfirmEmail;

public static class ConfirmEmailEndpoint
{
    internal static RouteHandlerBuilder MapConfirmEmailEndpoint(this IEndpointRouteBuilder endpoints)
    {
        return endpoints.MapGet("/confirm-email", async (string userId, string code, string tenant, string? lang, HttpContext context, IMediator mediator, CancellationToken cancellationToken) =>
        {
            // NopQueue: the link of the confirmation email opens in a browser, which gets a page in the
            // player's language; API clients keep the JSON answer.
            bool browser = context.Request.Headers.Accept.ToString().Contains("text/html", StringComparison.OrdinalIgnoreCase);
            if (!browser)
            {
                var result = await mediator.Send(new ConfirmEmailCommand(userId, code, tenant), cancellationToken);
                return Results.Ok(result);
            }

            bool confirmed;
            try
            {
                await mediator.Send(new ConfirmEmailCommand(userId, code, tenant), cancellationToken);
                confirmed = true;
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                confirmed = false;
            }
            string page = NopQueueAccountEmails.ConfirmedPage(NopQueueAccountEmails.Normalize(lang), confirmed);
            return Results.Content(page, "text/html; charset=utf-8");
        })
        .WithName("ConfirmEmail")
        .WithSummary("Confirm user email")
        .WithDescription("Confirm a user's email address.")
        .AllowAnonymous()
        .Produces(StatusCodes.Status200OK);
    }
}