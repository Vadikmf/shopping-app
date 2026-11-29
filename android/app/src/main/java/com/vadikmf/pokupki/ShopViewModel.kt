package com.vadikmf.pokupki

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** Состояние списка: позиции + строка поиска + сортировка. */
data class UiState(
    val toBuy: List<Item> = emptyList(),
    val bought: List<Item> = emptyList(),
    val query: String = "",
    val sortKey: String = "date",
)

class ShopViewModel(app: Application) : AndroidViewModel(app) {
    private val store = ItemStore(app)
    private val scope = app

    private val _state = MutableStateFlow(UiState())
    val state: StateFlow<UiState> = _state

    init {
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            val all = kotlinx.coroutines.withContext(Dispatchers.IO) { store.listAll() }
            _state.update {
                it.copy(
                    toBuy = all.filter { i -> !i.isPurchased },
                    bought = all.filter { i -> i.isPurchased },
                )
            }
        }
    }

    /** Список «Купить» с учётом поиска и сортировки (как в iOS displayBuy). */
    fun visibleBuy(s: UiState): List<Item> {
        val q = s.query.trim()
        val base = if (q.isEmpty()) s.toBuy
        else s.toBuy.filter { it.name.contains(q, ignoreCase = true) }
        return when (s.sortKey) {
            "price" -> base.sortedWith(
                compareBy<Item> { it.price == null }.thenBy { it.price ?: 0.0 }
                    .thenBy { it.createdAt },
            )
            "category" -> base.sortedWith(
                compareBy<Item> { it.categoryOrder }.thenBy { it.createdAt },
            )
            "name" -> base.sortedWith(
                compareBy(String.CASE_INSENSITIVE_ORDER) { it.name },
            )
            else -> base.sortedBy { it.createdAt }
        }
    }

    fun setQuery(q: String) = _state.update { it.copy(query = q) }
    fun setSort(key: String) = _state.update { it.copy(sortKey = key) }

    fun toggle(item: Item) {
        val updated = item.copy(
            isPurchased = !item.isPurchased,
            purchasedAt = if (!item.isPurchased) System.currentTimeMillis() else null,
        )
        mutate { store.update(updated) }
    }

    /** Добавление: повтор позиции = «+1» к количеству (как в iOS AddItemView). */
    fun add(draft: Item) {
        mutate { tx ->
            val all = store.listAll()
            val existing = all.firstOrNull {
                !it.isPurchased && it.name.equals(draft.name, ignoreCase = true)
            }
            if (existing != null) {
                existing.weight = (existing.weight ?: 0.0) + (draft.weight ?: 1.0)
                if (existing.unit == null) existing.unit = draft.unit ?: UnitKind.PIECE
                if (existing.price == null) existing.price = draft.price
                if (existing.category == ItemCategory.NONE.raw) existing.category = draft.category
                store.update(existing)
            } else {
                store.insert(draft)
            }
        }
        if (draft.reminderAt != null) {
            Reminders.schedule(scope.application, draft, draft.reminderAt!!)
        }
    }

    fun update(item: Item) {
        mutate { store.update(item) }
        if (item.reminderAt != null) {
            Reminders.schedule(scope.application, item, item.reminderAt!!)
        } else {
            Reminders.cancel(scope.application, item.id)
        }
    }

    fun delete(item: Item) {
        mutate { store.delete(item.id) }
        Reminders.cancel(scope.application, item.id)
    }

    fun restore(item: Item) {
        mutate { store.insert(item) }
    }

    private fun mutate(block: (ItemStore) -> Unit) {
        viewModelScope.launch(Dispatchers.IO) {
            block(store)
            refresh()
        }
    }
}
