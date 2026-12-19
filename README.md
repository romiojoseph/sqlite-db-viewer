# SQLite DB Viewer
A desktop application built with **Flutter** to view, inspect, and compare SQLite databases. You can explore data, examine schemas, visualize SQL DDL as ER diagrams, or export tables as CSV.

> This is a vibe-coded project, built entirely with AI assistance. I handled the design, while the logic was AI-generated and refined through iterative prompting. Use it or fork it.

## Key Features

- **Table Explorer and Data Grid**: Browse tables, views, indexes, flexible column resizing, pagination up to 500 rows, and inspect JSON/text cell details with formatting.
- **SQL Query Runner**: Execute custom queries in separate tabs.
- **Schema Inspection and Graph**: Inspect table structures, columns, nullability, foreign keys, triggers, and ER (Entity-Relationship) diagrams.
- **SQL to Diagram**: Paste raw SQLite schema SQL (`CREATE TABLE`, views, triggers, FTS5) to generate an interactive ER diagram in memory without creating a database file on disk. Accessible from the welcome screen or opened as multiple tabs from the sidebar.
- **Database Diff Checker**: Compare two database files side by side to detect structural changes and row-level data differences.
- **Global Search**: Search text across all tables and columns in a database at once.
- **Import and Export**: Import CSV, TSV, Parquet, and JSON files into tables of an open database, export individual tables/queries to CSV/TSV/JSON, or export the entire database as a zipped bundle.
- **Windows File Associations**: Release builds automatically register per-user file associations in Windows for `.db`, `.sqlite`, `.sqlite3`, `.parquet`, and `.sql` files so you can open them directly from File Explorer.

## Supported File Types

### Open & View
- `.db`, `.sqlite`, `.sqlite3` (SQLite databases)
- `.sql` (plain SQL scripts opened in temporary isolated environments)
- `.parquet` (Apache Parquet files)
- `.csv`, `.tsv` (delimited text files)

### Import into Database
- `.csv`, `.tsv`, `.parquet`, `.json` (available when a `.db`, `.sqlite`, or `.sqlite3` database is open)

## Getting Started

Make sure Flutter is installed on your system.

Clone the repo, `cd` into it, and run:

```bash
flutter pub get
flutter run -d windows
```

### Release Build & File Associations (Windows)

```powershell
.\build.ps1
```

Launch `build\windows\x64\runner\Release\DbLens.exe` once to register per-user file associations automatically. To remove them later:

```powershell
.\scripts\register_file_associations.ps1 -Unregister
```