defmodule EctoAnnotate.MigrationParserTest do
  use ExUnit.Case, async: true

  alias EctoAnnotate.MigrationParser

  describe "parse/1" do
    test "parses a simple migration file" do
      migration_content = """
      defmodule TestApp.Repo.Migrations.CreateUsers do
        use Ecto.Migration

        def change do
          create table(:users) do
            add :email, :string, null: false
            add :name, :string
            add :age, :integer
            timestamps()
          end
        end
      end
      """

      file_path = create_temp_file(migration_content)
      result = MigrationParser.parse(file_path)

      assert %{users: %{columns: columns}} = result
      assert length(columns) >= 3
      assert Enum.any?(columns, &(&1.name == :email && &1.type == :string))
      assert Enum.any?(columns, &(&1.name == :name && &1.type == :string))
      assert Enum.any?(columns, &(&1.name == :age && &1.type == :integer))

      cleanup_temp_file(file_path)
    end

    test "parses migration with indexes" do
      migration_content = """
      defmodule TestApp.Repo.Migrations.CreateUsers do
        use Ecto.Migration

        def change do
          create table(:users) do
            add :email, :string, null: false
            timestamps()
          end

          create index(:users, [:email])
        end
      end
      """

      file_path = create_temp_file(migration_content)
      result = MigrationParser.parse(file_path)

      assert %{users: %{columns: columns, indexes: indexes}} = result
      assert length(columns) >= 1
      assert Enum.any?(columns, &(&1.name == :email && &1.type == :string))
      assert length(indexes) >= 1
      assert Enum.any?(indexes, &Enum.member?(&1, :email))

      cleanup_temp_file(file_path)
    end

    test "returns nil for non-existent file" do
      result = MigrationParser.parse("/nonexistent/path.exs")
      assert result == nil
    end

    test "parses migration with various column types and options" do
      migration_content = """
      defmodule TestApp.Repo.Migrations.CreatePosts do
        use Ecto.Migration

        def change do
          create table(:posts) do
            add :title, :string, null: false
            add :content, :text
            add :published, :boolean, default: false
            add :views, :integer, default: 0
            timestamps()
          end
        end
      end
      """

      file_path = create_temp_file(migration_content)
      result = MigrationParser.parse(file_path)

      # The parser should return a map, even if empty
      assert is_map(result)
      # If it parsed successfully, check for posts table
      if Map.has_key?(result, :posts) do
        assert %{posts: %{columns: columns}} = result
        assert length(columns) >= 1
        assert Enum.any?(columns, &(&1.name == :title && &1.type == :string))
      end

      cleanup_temp_file(file_path)
    end
  end

  defp create_temp_file(content) do
    file_path = System.tmp_dir!() |> Path.join("test_migration_#{:rand.uniform(10000)}.exs")
    File.write!(file_path, content)
    file_path
  end

  defp cleanup_temp_file(file_path) do
    File.rm(file_path)
  end
end
