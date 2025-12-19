# EctoAnnotate

A Mix task to annotate your Ecto schemas with database column information, relationships, and associations - inspired by Ruby's `annotate` gem and `schema_plus`.

## Features

- 🔍 Scans all Ecto migrations to extract table and column information
- 📋 Parses Ecto schemas to detect associations and relationships
- 🎨 Beautiful colored CLI output
- 🔗 Shows `belongs_to`, `has_many`, `has_one`, and `many_to_many` associations
- 📊 Displays column types, options, and constraints

## Installation

Add `ecto_annotate` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:ecto_annotate, "~> 0.1.0", only: :dev}
  ]
end
```

Then run:

```bash
mix deps.get
```

## Usage

Run the Mix task in your project:

```bash
mix ecto_annotate
```

This will scan all migrations in `priv/repo/migrations/` and all schema files in `lib/`, then display a beautiful formatted output showing:

- Table names
- Module names
- All columns with their types
- Column options (null, default, etc.)
- All associations (belongs_to, has_many, has_one, many_to_many)

### Output Format

The default output is a colored table format. You can also output JSON:

```bash
mix ecto_annotate --format json
```

## Example Output

```
================================================================================
Table: users
================================================================================
Module: MyApp.User

Columns:
--------------------------------------------------------------------------------
  id : integer (id)
  email : string (string) [null: false]
  name : string (string)
  inserted_at : naive_datetime (naive_datetime)
  updated_at : naive_datetime (naive_datetime)

Associations:
--------------------------------------------------------------------------------
  has_many :posts -> MyApp.Post
  has_one :profile -> MyApp.Profile
```

## Development

To contribute or develop locally:

```bash
git clone <repository>
cd ecto_annotate
mix deps.get
mix test
```

## License

MIT
