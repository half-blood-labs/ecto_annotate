defmodule TestApp.Profile do
  use Ecto.Schema

  # == Schema Information
  #
  # Table name: profiles
  #
  # Primary Key: integer id
  #
  # Columns:
  #   avatar_url : string (string)
  #   location : string (string)
  #   user_id : references [null: :false, unique: :true]
  #   website : string (string)

  # Indexes:
  #   index_profiles_on_user_id: [user_id]

  # Foreign Keys:
  #   user_id -> users.id (on_delete: delete_all)

  # Associations:
  #   belongs_to :user -> TestApp.User (integer id)

  schema "profiles" do
    field(:avatar_url, :string)
    field(:website, :string)
    field(:location, :string)

    belongs_to(:user, TestApp.User)

    timestamps()
  end
end
