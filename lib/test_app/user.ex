defmodule TestApp.User do
  use Ecto.Schema

  schema "users" do
    field(:email, :string)
    field(:name, :string)
    field(:age, :integer)
    field(:is_active, :boolean, default: true)
    field(:bio, :string)
    field(:balance, :decimal)

    has_many(:posts, TestApp.Post)
    has_one(:profile, TestApp.Profile)

    timestamps()
  end
end
