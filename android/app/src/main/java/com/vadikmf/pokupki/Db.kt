package com.vadikmf.pokupki

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import java.util.UUID

/** Хранилище позиций (SQLite; без внешних зависимостей). */
class ItemStore(context: Context) {
    private val db = Db(context)

    fun listAll(): List<Item> =
        db.readableDatabase.rawQuery(
            "SELECT id,name,weight,unit,price,category,purchased,created,purchased_at,reminder_at FROM items",
            null,
        ).use { c ->
            val out = ArrayList<Item>()
            while (c.moveToNext()) {
                out.add(
                    Item(
                        id = c.getString(0),
                        name = c.getString(1),
                        weight = if (c.isNull(2)) null else c.getDouble(2),
                        unit = UnitKind.from(if (c.isNull(3)) null else c.getString(3)),
                        price = if (c.isNull(4)) null else c.getDouble(4),
                        category = c.getString(5),
                        isPurchased = c.getInt(6) != 0,
                        createdAt = c.getLong(7),
                        purchasedAt = if (c.isNull(8)) null else c.getLong(8),
                        reminderAt = if (c.isNull(9)) null else c.getLong(9),
                    ),
                )
            }
            out
        }

    fun insert(item: Item) {
        db.writableDatabase.insert("items", null, valuesOf(item))
    }

    fun update(item: Item) {
        db.writableDatabase.update("items", valuesOf(item), "id=?", arrayOf(item.id))
    }

    fun delete(id: String) {
        db.writableDatabase.delete("items", "id=?", arrayOf(id))
    }

    private fun valuesOf(i: Item) = ContentValues().apply {
        put("id", i.id)
        put("name", i.name)
        if (i.weight == null) putNull("weight") else put("weight", i.weight)
        if (i.unit == null) putNull("unit") else put("unit", i.unit!!.raw)
        if (i.price == null) putNull("price") else put("price", i.price)
        put("category", i.category)
        put("purchased", if (i.isPurchased) 1 else 0)
        put("created", i.createdAt)
        if (i.purchasedAt == null) putNull("purchased_at") else put("purchased_at", i.purchasedAt)
        if (i.reminderAt == null) putNull("reminder_at") else put("reminder_at", i.reminderAt)
    }

    private class Db(context: Context) :
        SQLiteOpenHelper(context.applicationContext, "shopping.db", null, 1) {
        override fun onCreate(db: SQLiteDatabase) {
            db.execSQL(
                """
                CREATE TABLE items(
                  id TEXT PRIMARY KEY,
                  name TEXT NOT NULL,
                  weight REAL,
                  unit TEXT,
                  price REAL,
                  category TEXT NOT NULL DEFAULT 'none',
                  purchased INTEGER NOT NULL DEFAULT 0,
                  created INTEGER NOT NULL,
                  purchased_at INTEGER,
                  reminder_at INTEGER
                )
                """.trimIndent(),
            )
        }

        override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit
    }

    companion object {
        fun newId(): String = UUID.randomUUID().toString()
    }
}
