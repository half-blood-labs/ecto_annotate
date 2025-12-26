defmodule TestApp.Post do
  use Ecto.Schema

  schema "posts" do
    field(:title, :string)
    field(:content, :string)
    field(:published, :boolean, default: false)
    field(:views, :integer, default: 0)

    belongs_to(:user, TestApp.User)

    timestamps()
  end
end
