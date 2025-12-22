defmodule TestApp.Repo.Migrations.CreateProfiles do
  use Ecto.Migration

  def change do
    create table(:profiles) do
      add :avatar_url, :string
      add :website, :string
      add :location, :string
      add :user_id, references(:users, on_delete: :delete_all), null: false, unique: true

      timestamps()
    end

    create index(:profiles, [:user_id])
  end
end
