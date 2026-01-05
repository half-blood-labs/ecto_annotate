defmodule EctoAnnotate.AnnotationWriter do
  @moduledoc """
  Writes annotations to schema files.
  """

  alias EctoAnnotate.SchemaParser

  def annotate_file(file_path, migrations, position \\ :before) do
    case File.read(file_path) do
      {:ok, content} ->
        schema = SchemaParser.parse(file_path)

        if schema && schema.table do
          migration_info = Map.get(migrations, schema.table, %{})
          annotation = generate_annotation(schema, migration_info)
          updated_content = insert_annotation(content, annotation, position, schema)
          File.write!(file_path, updated_content)
          {:ok, file_path}
        else
          {:error, :not_a_schema}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  def remove_annotations(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        updated_content = remove_annotation_block(content)
        File.write!(file_path, updated_content)
        {:ok, file_path}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp generate_annotation(schema, migration_info) do
    base_lines = [
      "# == Schema Information",
      "#",
      "# Table name: #{schema.table}",
      "#",
      "# Primary Key: #{format_primary_key(schema, migration_info)}",
      "#"
    ]

    # Add columns
    columns = combine_columns(schema.fields, migration_info)

    column_lines =
      if columns != [] do
        ["# Columns:"] ++
          Enum.map(columns, fn col -> "#   #{format_column_for_annotation(col)}" end) ++ [""]
      else
        []
      end

    # Add indexes
    indexes = Map.get(migration_info, :indexes, [])

    index_lines =
      if indexes != [] do
        ["# Indexes:"] ++
          Enum.map(indexes, fn idx ->
            unique_str = if idx.unique, do: " (unique)", else: ""

            "#   index_#{schema.table}_on_#{Enum.join(Enum.map(idx.columns, &Atom.to_string/1), "_and_")}: [#{Enum.join(Enum.map(idx.columns, &Atom.to_string/1), ", ")}]#{unique_str}"
          end) ++ [""]
      else
        []
      end

    # Add foreign keys
    foreign_keys = Map.get(migration_info, :foreign_keys, [])

    fk_lines =
      if foreign_keys != [] do
        ["# Foreign Keys:"] ++
          Enum.map(foreign_keys, fn fk ->
            if fk.references_table do
              opts_list = []

              opts_list =
                if fk.on_delete, do: opts_list ++ ["on_delete: #{fk.on_delete}"], else: opts_list

              opts_list =
                if fk.on_update, do: opts_list ++ ["on_update: #{fk.on_update}"], else: opts_list

              opts_str = if opts_list != [], do: " (#{Enum.join(opts_list, ", ")})", else: ""
              "#   #{fk.column} -> #{fk.references_table}.id#{opts_str}"
            end
          end) ++ [""]
      else
        []
      end

    # Add associations
    associations = schema.associations

    has_associations =
      associations.belongs_to != [] or
        associations.has_many != [] or
        associations.has_one != [] or
        associations.many_to_many != []

    assoc_lines =
      if has_associations do
        ["# Associations:"] ++
          Enum.map(associations.belongs_to, fn assoc ->
            id_type = format_id_type(Map.get(assoc, :id_type, :id))
            "#   belongs_to :#{assoc.name} -> #{inspect(assoc.module)} (#{id_type})"
          end) ++
          Enum.map(associations.has_one, fn assoc ->
            id_type = format_id_type(Map.get(assoc, :id_type, :id))
            "#   has_one :#{assoc.name} -> #{inspect(assoc.module)} (#{id_type})"
          end) ++
          Enum.map(associations.has_many, fn assoc ->
            id_type = format_id_type(Map.get(assoc, :id_type, :id))
            "#   has_many :#{assoc.name} -> #{inspect(assoc.module)} (#{id_type})"
          end) ++
          Enum.map(associations.many_to_many, fn assoc ->
            id_type = format_id_type(Map.get(assoc, :id_type, :id))
            "#   many_to_many :#{assoc.name} -> #{inspect(assoc.module)} (#{id_type})"
          end) ++ [""]
      else
        []
      end

    all_lines = base_lines ++ column_lines ++ index_lines ++ fk_lines ++ assoc_lines
    Enum.join(all_lines, "\n")
  end

  defp format_primary_key(schema, migration_info) do
    primary_key = Map.get(migration_info, :primary_key)
    schema_pk_type = Map.get(schema, :primary_key_type)
    pk_type = schema_pk_type || primary_key || :id
    format_id_type(pk_type)
  end

  defp format_id_type(:binary_id), do: "binary_id"
  defp format_id_type(:id), do: "integer id"
  defp format_id_type(nil), do: "no primary key"
  defp format_id_type(type), do: "#{type}"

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

  defp format_column_for_annotation(column) do
    type = format_column_type(column)
    opts = format_column_opts(column.opts || %{})
    "#{column.name} : #{type}#{opts}"
  end

  defp format_column_type(column) do
    case column do
      %{type: type, schema_type: schema_type} when not is_nil(schema_type) ->
        "#{type} (#{schema_type})"

      %{type: type} ->
        "#{type}"

      _ ->
        "unknown"
    end
  end

  defp format_column_opts(opts) when map_size(opts) == 0, do: ""

  defp format_column_opts(opts) do
    opts_str =
      opts
      |> Enum.map(fn {key, value} -> "#{key}: #{format_value(value)}" end)
      |> Enum.join(", ")

    " [#{opts_str}]"
  end

  defp format_value(value) when is_binary(value), do: "\"#{value}\""
  defp format_value(value) when is_atom(value), do: ":#{value}"
  defp format_value(value), do: inspect(value)

  defp insert_annotation(content, annotation, :top, _schema) do
    # Remove existing annotation block
    content = remove_annotation_block(content)

    # Find defmodule line
    case String.split(content, "defmodule", parts: 2) do
      [before_module, rest] ->
        # Check if there's any code before defmodule
        if String.trim(before_module) == "" do
          # No code before defmodule, insert at top
          annotation <> "\n\n" <> "defmodule" <> rest
        else
          # Keep existing code before defmodule
          before_module <> annotation <> "\n\n" <> "defmodule" <> rest
        end

      _ ->
        # No defmodule found, just prepend
        annotation <> "\n\n" <> content
    end
  end

  defp insert_annotation(content, annotation, :before, schema) do
    # Remove existing annotation block
    content = remove_annotation_block(content)

    # Find schema declaration using simple string split
    table_name = Atom.to_string(schema.table)
    schema_declaration = "schema \"#{table_name}\" do"

    case String.split(content, schema_declaration, parts: 2) do
      [before_schema, rest] when rest != "" ->
        # Insert annotation before schema declaration
        before_schema <> annotation <> "\n" <> schema_declaration <> rest

      _ ->
        # Try with single quotes
        schema_declaration_single = "schema '#{table_name}' do"

        case String.split(content, schema_declaration_single, parts: 2) do
          [before_schema, rest] when rest != "" ->
            before_schema <> annotation <> "\n" <> schema_declaration_single <> rest

          _ ->
            # Schema not found, try to insert before defmodule
            insert_annotation(content, annotation, :top, schema)
        end
    end
  end

  defp remove_annotation_block(content) do
    # Remove existing annotation block
    # Match from "# == Schema Information" to the line before "defmodule" or "schema"
    pattern = ~r/# == Schema Information.*?\n(?=defmodule|schema\s+["'])/s

    content
    |> String.replace(pattern, "")
    # Clean up multiple newlines
    |> String.replace(~r/\n{3,}/, "\n\n")
    # Remove leading newlines
    |> String.replace(~r/\A\n+/, "")
    # Remove any leading whitespace
    |> String.trim_leading()
  end
end
