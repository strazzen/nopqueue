using FSH.Framework.Storage.Local;
using Microsoft.AspNetCore.Http.Features;

namespace NopQueue.Api;

/// <summary>
/// NopQueue: receives the uploads that local storage presigns as <c>local://upload/{token}</c> (the kit has
/// no receiver for them) and writes the bytes under the web root, where the API already serves static
/// files. Clients map <c>local://upload/</c> to <c>{api}/local-upload/</c>. Mapped only with local
/// storage (<c>Storage:Provider</c> = local), in any environment: on a single server the web root can be
/// moved outside the deployed files with <c>ASPNETCORE_WEBROOT</c>. With S3 the presigned URLs go
/// straight to the bucket and this endpoint does not exist.
/// </summary>
internal static class LocalUploads
{
    public static void MapLocalUploads(this WebApplication app)
    {
        string provider = app.Configuration["Storage:Provider"] ?? "local";
        if (!string.Equals(provider, "local", StringComparison.OrdinalIgnoreCase)) return;

        app.MapPut("/local-upload/{token}", async (string token, HttpContext http, CancellationToken ct) =>
            {
                LocalPresignToken? entry = LocalStorageService.SharedTokenStore.Consume(token);
                if (entry is null) return Results.NotFound();

                long? declared = http.Request.ContentLength;
                if (declared is null || declared > entry.MaxBytes) return Results.StatusCode(StatusCodes.Status413PayloadTooLarge);

                // The token's limit, not Kestrel's default (30 MB), decides: videos can be larger.
                IHttpMaxRequestBodySizeFeature? limit = http.Features.Get<IHttpMaxRequestBodySizeFeature>();
                if (limit is { IsReadOnly: false }) limit.MaxRequestBodySize = entry.MaxBytes;

                string root = app.Environment.WebRootPath
                    ?? Path.Combine(app.Environment.ContentRootPath, "wwwroot");
                string fullPath = Path.GetFullPath(Path.Combine(root, entry.StorageKey.TrimStart('/')));
                if (!fullPath.StartsWith(Path.GetFullPath(root), StringComparison.OrdinalIgnoreCase))
                {
                    return Results.BadRequest();
                }

                Directory.CreateDirectory(Path.GetDirectoryName(fullPath)!);
                await using (FileStream file = File.Create(fullPath))
                {
                    await http.Request.Body.CopyToAsync(file, ct).ConfigureAwait(false);
                }
                return Results.Ok();
            })
            .AllowAnonymous() // the one-shot token is the credential, like a presigned S3 URL
            .ExcludeFromDescription();
    }
}
