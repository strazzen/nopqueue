using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace NopQueue.Migrations.PostgreSQL.Queues
{
    /// <inheritdoc />
    public partial class AddCounterButtons : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "CounterButtons",
                schema: "queues",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    TenantId = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    SiteId = table.Column<Guid>(type: "uuid", nullable: false),
                    CounterId = table.Column<Guid>(type: "uuid", nullable: false),
                    Name = table.Column<string>(type: "character varying(60)", maxLength: 60, nullable: false),
                    TokenHash = table.Column<string>(type: "character varying(64)", maxLength: 64, nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    LastPressedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_CounterButtons", x => x.Id);
                    table.ForeignKey(
                        name: "FK_CounterButtons_Counters_CounterId",
                        column: x => x.CounterId,
                        principalSchema: "queues",
                        principalTable: "Counters",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_CounterButtons_CounterId",
                schema: "queues",
                table: "CounterButtons",
                column: "CounterId");

            migrationBuilder.CreateIndex(
                name: "IX_CounterButtons_TenantId",
                schema: "queues",
                table: "CounterButtons",
                column: "TenantId");

            migrationBuilder.CreateIndex(
                name: "IX_CounterButtons_TokenHash",
                schema: "queues",
                table: "CounterButtons",
                column: "TokenHash",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "CounterButtons",
                schema: "queues");
        }
    }
}
