using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace NopQueue.Migrations.PostgreSQL.Queues
{
    /// <inheritdoc />
    public partial class AddSiteQr : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "WebKeyHash",
                schema: "queues",
                table: "Tickets",
                type: "character varying(64)",
                maxLength: 64,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "QrCode",
                schema: "queues",
                table: "Sites",
                type: "character varying(16)",
                maxLength: 16,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "QrEnabled",
                schema: "queues",
                table: "Sites",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<bool>(
                name: "AllowQr",
                schema: "queues",
                table: "Services",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.CreateIndex(
                name: "IX_Tickets_WebKeyHash",
                schema: "queues",
                table: "Tickets",
                column: "WebKeyHash",
                unique: true,
                filter: "\"WebKeyHash\" IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_Sites_QrCode",
                schema: "queues",
                table: "Sites",
                column: "QrCode",
                unique: true,
                filter: "\"QrCode\" IS NOT NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_Tickets_WebKeyHash",
                schema: "queues",
                table: "Tickets");

            migrationBuilder.DropIndex(
                name: "IX_Sites_QrCode",
                schema: "queues",
                table: "Sites");

            migrationBuilder.DropColumn(
                name: "WebKeyHash",
                schema: "queues",
                table: "Tickets");

            migrationBuilder.DropColumn(
                name: "QrCode",
                schema: "queues",
                table: "Sites");

            migrationBuilder.DropColumn(
                name: "QrEnabled",
                schema: "queues",
                table: "Sites");

            migrationBuilder.DropColumn(
                name: "AllowQr",
                schema: "queues",
                table: "Services");
        }
    }
}
