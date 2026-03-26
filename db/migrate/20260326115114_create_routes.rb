class CreateRoutes < ActiveRecord::Migration[8.1]
  def change
    create_table :routes do |t|
      t.string :name, null: false
      t.text :description
      t.text :gpx_data, null: false
      t.line_string :geometry, geographic: true, srid: 4326, null: false
      t.integer :distance_in_km
      t.integer :elevation_in_meters

      t.timestamps
    end

    add_index :routes, :geometry, using: :gist
  end
end
