// ============================================================================
// Power Query (M) Scripts for IPL Star Schema Ingestion
// ============================================================================
// Update `pDataFolder` parameter to your local `data/processed` path OR
// switch to the Oracle Database connector template below.

// --- Parameter: pDataFolder ---
// "C:\Users\PC\.gemini\antigravity\scratch\ipl-player-performance-dashboard\data\processed" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]

// --- 1. DIM_PLAYER (CSV Source) ---
let
    Source = Csv.Document(File.Contents(pDataFolder & "\dim_player.csv"), [Delimiter=",", Columns=3, Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    ChangedType = Table.TransformColumnTypes(PromotedHeaders, {{"player_id", Int64.Type}, {"player_name", type text}, {"is_verified_sample", type text}})
in
    ChangedType

// --- 2. DIM_PLAYER_A (Disconnected Copy for Player Comparison Slicer A) ---
let
    Source = DIM_PLAYER,
    KeepCols = Table.SelectColumns(Source, {"player_id", "player_name"})
in
    KeepCols

// --- 3. DIM_PLAYER_B (Disconnected Copy for Player Comparison Slicer B) ---
let
    Source = DIM_PLAYER,
    KeepCols = Table.SelectColumns(Source, {"player_id", "player_name"})
in
    KeepCols

// --- 4. Optional Oracle Database Connection Template ---
/*
let
    Source = Oracle.Database("localhost:1521/XEPDB1", [HierarchicalNavigation=true]),
    Schema = Source{[Schema="IPL_ANALYTICS"]}[Data],
    FACT_BATTING_INNINGS = Schema{[Name="FACT_BATTING_INNINGS"]}[Data]
in
    FACT_BATTING_INNINGS
*/
