package com.vadikmf.pokupki

import java.text.NumberFormat
import java.util.Locale
import kotlin.math.roundToLong

/** Единицы измерения для веса / количества (зеркаляет iOS Unit). */
enum class UnitKind(val raw: String) {
    GRAM("г"), KILOGRAM("кг"), ML("мл"), LITER("л"), PIECE("шт"), PACK("упак");

    /** Единицы счёта: количество задаётся целым степпером, а не дробным весом. */
    val isCount: Boolean get() = this == PIECE || this == PACK

    companion object {
        fun from(raw: String?): UnitKind? = entries.firstOrNull { it.raw == raw }
    }
}

/** Категория позиции (зеркаляет iOS ItemCategory). */
enum class ItemCategory(val raw: String, val title: String) {
    NONE("none", "Без категории"),
    GROCERY("grocery", "Продукты"),
    PRODUCE("produce", "Фрукты и овощи"),
    DAIRY("dairy", "Молочное"),
    MEAT("meat", "Мясо и рыба"),
    BAKERY("bakery", "Хлеб и выпечка"),
    DRINKS("drinks", "Напитки"),
    HOUSEHOLD("household", "Бытовое"),
    OTHER("other", "Другое");

    val order: Int get() = ordinal

    companion object {
        fun from(raw: String?): ItemCategory =
            entries.firstOrNull { it.raw == raw } ?: OTHER
    }
}

/** Одна позиция списка покупок. name обязателен; вес и цена — по желанию. */
data class Item(
    val id: String,
    var name: String,
    var weight: Double? = null,
    var unit: UnitKind? = null,
    var price: Double? = null,
    var category: String = ItemCategory.NONE.raw,
    var isPurchased: Boolean = false,
    var createdAt: Long = System.currentTimeMillis(),
    var purchasedAt: Long? = null,
    var reminderAt: Long? = null,
) {
    val categoryTitle: String get() = ItemCategory.from(category).title
    val categoryOrder: Int get() = ItemCategory.from(category).order

    /** Подпись под названием: "1,2 кг". Пустая строка, если ничего не указано. */
    val subtitle: String
        get() = if (weight != null && unit != null) formatNumber(weight!!) + " " + unit!!.raw else ""

    /** Цена в валюте устройства: "89,00 ₽". */
    val priceText: String? get() = price?.let { currencyFormat().format(it) }

    companion object {
        fun formatNumber(v: Double): String =
            if (v == v.roundToLong().toDouble()) v.roundToLong().toString()
            else String.format(Locale.US, "%.2f", v).replace('.', ',')

        fun currencyText(v: Double): String = currencyFormat().format(v)

        private fun currencyFormat(): NumberFormat =
            NumberFormat.getCurrencyInstance(Locale.getDefault())

        /** Принимает и «1,2», и «1.2», и «1 2». */
        fun parseNumber(s: String): Double? =
            s.replace(" ", "").replace(',', '.').toDoubleOrNull()
    }
}
