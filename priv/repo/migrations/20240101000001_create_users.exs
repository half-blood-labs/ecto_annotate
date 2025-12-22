defmodule TestApp.Repo.Migrations.CreateUsers do
  use Ecto.Migration

  def change do
    create table(:users) do
      add :email, :string, null: false
      add :name, :string
      add :age, :integer
      add :is_active, :boolean, default: true
      add :bio, :text
      add :balance, :decimal, precision: 10, scale: 2, default: 0.0

      timestamps()
    end

    create unique_index(:users, [:email])
  end
end
