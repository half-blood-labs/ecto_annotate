defmodule TestApp.Profile do
  use Ecto.Schema

  schema "profiles" do
    field(:avatar_url, :string)
    field(:website, :string)
    field(:location, :string)

    belongs_to(:user, TestApp.User)

    timestamps()
  end
end
