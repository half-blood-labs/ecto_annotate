defmodule TestApp.Post do
  use Ecto.Schema

  # == Schema Information
  #
  # Table name: posts
  #
  # Primary Key: integer id
  #
  # Columns:
  #   content : text (string)
  #   published : boolean (boolean) [default: :false]
  #   title : string (string) [null: :false]
  #   user_id : references [null: :false]
  #   views : integer (integer) [default: 0]

  # Indexes:
  #   index_posts_on_user_id: [user_id]
  #   index_posts_on_published: [published]

  # Foreign Keys:
  #   user_id -> users.id (on_delete: delete_all)

  # Associations:
  #   belongs_to :user -> TestApp.User (integer id)

  schema "posts" do
    field(:title, :string)
    field(:content, :string)
    field(:published, :boolean, default: false)
    field(:views, :integer, default: 0)

    belongs_to(:user, TestApp.User)

    timestamps()
  end
end
