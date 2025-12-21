defmodule EctoAnnotate.Formatter do
  @moduledoc """
  Formats output with beautiful colors for CLI display.
  """

  @colors %{
    header: [:bright, :cyan],
    table_name: [:bright, :yellow],
    column_name: [:green],
    column_type: [:blue],
    association: [:magenta],
    belongs_to: [:cyan],
    has_many: [:yellow],
    has_one: [:blue],
    many_to_many: [:magenta],
    separator: [:white],
    dim: [:bright, :black]
  }

  def header(text) do
    colorize(text, @colors.header)
  end

  def print_table_info(table, schema, migration_info) do
    IO.puts("")
    IO.puts(separator("=", 80))
    IO.puts(colorize("Table: #{table}", @colors.table_name))
    IO.puts(separator("=", 80))

    # Print module name
    if schema.module do
      IO.puts(colorize("Module: #{inspect(schema.module)}", @colors.dim))
      IO.puts("")
    end

    # Print columns
    print_columns(schema, migration_info)

    # Print associations
    print_associations(schema.associations)

    IO.puts("")
  end

  defp print_columns(schema, migration_info) do
    IO.puts(colorize("Columns:", @colors.header))
    IO.puts(separator("-", 80))

    # Combine schema fields with migration columns
    all_columns = combine_columns(schema.fields, migration_info)

    if Enum.empty?(all_columns) do
      IO.puts(colorize("  (no columns found)", @colors.dim))
    else
      Enum.each(all_columns, fn column ->
        print_column(column)
      end)
    end

    IO.puts("")
  end

  defp combine_columns(schema_fields, migration_info) do
    migration_columns = Map.get(migration_info, :columns, [])

    # Create a map of all columns
    column_map =
      migration_columns
      |> Enum.map(fn col -> {col.name, col} end)
      |> Enum.into(%{})

    # Merge with schema fields
    schema_fields
    |> Enum.reduce(column_map, fn field, acc ->
      if Map.has_key?(acc, field.name) do
        Map.update!(acc, field.name, fn col ->
          Map.put(col, :schema_type, field.type)
        end)
      else
        Map.put(acc, field.name, %{
          name: field.name,
          type: field.type,
          schema_type: field.type,
          opts: field.opts
        })
      end
    end)
    |> Map.values()
    |> Enum.sort_by(& &1.name)
  end

  defp print_column(column) do
    name = colorize("  #{column.name}", @colors.column_name)
    type = colorize("#{format_type(column)}", @colors.column_type)
    opts = format_opts(column.opts || %{})

    line = "#{name} : #{type}#{opts}"
    IO.puts(line)
  end

  defp format_type(column) do
    case column do
      %{type: type, schema_type: schema_type} when not is_nil(schema_type) ->
        "#{type} (#{schema_type})"

      %{type: type} ->
        "#{type}"

      _ ->
        "unknown"
    end
  end

  defp format_opts(opts) when map_size(opts) == 0, do: ""

  defp format_opts(opts) do
    opts_str =
      opts
      |> Enum.map(fn {key, value} -> "#{key}: #{format_value(value)}" end)
      |> Enum.join(", ")

    colorize(" [#{opts_str}]", @colors.dim)
  end

  defp format_value(value) when is_binary(value), do: "\"#{value}\""
  defp format_value(value) when is_atom(value), do: ":#{value}"
  defp format_value(value), do: inspect(value)

  defp print_associations(associations) do
    has_associations =
      associations.belongs_to != [] or
        associations.has_many != [] or
        associations.has_one != [] or
        associations.many_to_many != []

    if has_associations do
      IO.puts(colorize("Associations:", @colors.header))
      IO.puts(separator("-", 80))

      print_association_type("belongs_to", associations.belongs_to, @colors.belongs_to)
      print_association_type("has_one", associations.has_one, @colors.has_one)
      print_association_type("has_many", associations.has_many, @colors.has_many)
      print_association_type("many_to_many", associations.many_to_many, @colors.many_to_many)
    end
  end

  defp print_association_type(type_name, associations, color) when associations != [] do
    Enum.each(associations, fn assoc ->
      name = colorize("  #{type_name}", color)
      module = colorize("#{inspect(assoc.module)}", @colors.association)
      IO.puts("#{name} :#{assoc.name} -> #{module}")
    end)
  end

  defp print_association_type(_, _, _), do: nil

  defp separator(char, length) do
    String.duplicate(char, length)
    |> colorize(@colors.separator)
  end

  defp colorize(text, colors) when is_list(colors) do
    colored_text =
      Enum.reduce(colors, text, fn color, acc ->
        apply(IO.ANSI, color, []) <> acc
      end)

    colored_text <> IO.ANSI.reset()
  end

  defp colorize(text, color) do
    apply(IO.ANSI, color, []) <> text <> IO.ANSI.reset()
  end
end
