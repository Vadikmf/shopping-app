package com.vadikmf.pokupki

import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.ShoppingCart
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Snackbar
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MainScreen(vm: ShopViewModel = viewModel()) {
    val state by vm.state.collectAsStateWithLifecycle()
    var tab by rememberSaveable { mutableIntStateOf(0) }
    var showingAdd by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<Item?>(null) }
    var sortMenu by remember { mutableStateOf(false) }
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()

    val notifLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { /* решение принимает система */ }
    val requestNotifPermission: () -> Unit = {
        if (Build.VERSION.SDK_INT >= 33) {
            notifLauncher.launch(android.Manifest.permission.POST_NOTIFICATIONS)
        }
    }

    val visible = vm.visibleBuy(state)
    val total = visible.sumOf { it.price ?: 0.0 }
    val boughtSorted = state.bought.sortedByDescending { it.purchasedAt ?: it.createdAt }

    Scaffold(
        snackbarHost = {
            SnackbarHost(snackbar) { data ->
                Snackbar(snackbarData = data)
            }
        },
        bottomBar = {
            NavigationBar {
                NavigationBarItem(
                    selected = tab == 0,
                    onClick = { tab = 0 },
                    icon = {
                        BadgedBox(badge = { if (state.toBuy.isNotEmpty()) Badge { Text("${state.toBuy.size}") } }) {
                            Icon(Icons.Default.ShoppingCart, contentDescription = null)
                        }
                    },
                    label = { Text("Купить") },
                )
                NavigationBarItem(
                    selected = tab == 1,
                    onClick = { tab = 1 },
                    icon = {
                        BadgedBox(badge = { if (state.bought.isNotEmpty()) Badge { Text("${state.bought.size}") } }) {
                            Icon(Icons.Default.CheckCircle, contentDescription = null)
                        }
                    },
                    label = { Text("Куплено") },
                )
            }
        },
    ) { pads ->
        Box(
            Modifier
                .padding(pads)
                .fillMaxSize(),
            contentAlignment = Alignment.TopCenter,
        ) {
            Column(
                Modifier
                    .widthIn(max = 760.dp)
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp),
            ) {
                Spacer(Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        if (tab == 0) "Купить" else "Куплено",
                        style = MaterialTheme.typography.headlineMedium,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.weight(1f),
                    )
                    if (tab == 0) {
                        Box {
                            IconButton(onClick = { sortMenu = true }) {
                                Icon(Icons.Default.MoreVert, contentDescription = "Сортировка")
                            }
                            DropdownMenu(expanded = sortMenu, onDismissRequest = { sortMenu = false }) {
                                SortItem("По дате добавления", "date", state.sortKey) { sortMenu = false; vm.setSort(it) }
                                SortItem("По цене", "price", state.sortKey) { sortMenu = false; vm.setSort(it) }
                                SortItem("По категории", "category", state.sortKey) { sortMenu = false; vm.setSort(it) }
                                SortItem("По названию", "name", state.sortKey) { sortMenu = false; vm.setSort(it) }
                            }
                        }
                    }
                    IconButton(onClick = { showingAdd = true }) {
                        Icon(Icons.Default.Add, contentDescription = "Добавить")
                    }
                }

                if (tab == 0) {
                    OutlinedTextField(
                        value = state.query,
                        onValueChange = { vm.setQuery(it) },
                        placeholder = { Text("Поиск") },
                        leadingIcon = { Icon(Icons.Default.Search, contentDescription = null) },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
                    )
                }

                val list = if (tab == 0) visible else boughtSorted
                if (list.isEmpty()) {
                    Column(
                        Modifier.fillMaxWidth().padding(top = 64.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(
                            if (tab == 0) "Покупать нечего" else "Пусто",
                            style = MaterialTheme.typography.titleMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                        Text(
                            if (tab == 0) "Нажмите «+», чтобы добавить позицию."
                            else "Отметьте позицию кружком — она попадёт сюда.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.padding(top = 6.dp),
                        )
                    }
                } else {
                    LazyColumn(Modifier.fillMaxSize()) {
                        items(list, key = { it.id }) { item ->
                            ItemRow(
                                item = item,
                                onToggle = { vm.toggle(item) },
                                onEdit = { editing = item },
                            )
                        }
                        if (tab == 0) {
                            item {
                                Text(
                                    "Предполагаемая сумма: ${Item.currencyText(total)}",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    modifier = Modifier.fillMaxWidth()
                                        .padding(vertical = 14.dp),
                                    textAlign = TextAlign.Center,
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    if (showingAdd) {
        AddEditSheet(
            initial = null,
            onDismiss = { showingAdd = false },
            onSave = { draft ->
                showingAdd = false
                vm.add(draft)
            },
            onDelete = null,
            onRequestNotifPermission = requestNotifPermission,
        )
    }

    editing?.let { item ->
        AddEditSheet(
            initial = item,
            onDismiss = { editing = null },
            onSave = { updated ->
                editing = null
                vm.update(updated)
            },
            onDelete = {
                editing = null
                vm.delete(item)
                val snapshot = item
                scope.launch {
                    val result = snackbar.showSnackbar(
                        message = "Позиция удалена",
                        actionLabel = "Отменить",
                    )
                    if (result == SnackbarResult.ActionPerformed) vm.restore(snapshot)
                }
            },
            onRequestNotifPermission = requestNotifPermission,
        )
    }
}

@Composable
private fun SortItem(title: String, key: String, selected: String, onPick: (String) -> Unit) {
    DropdownMenuItem(
        text = { Text(title) },
        onClick = { onPick(key) },
        leadingIcon = {
            if (selected == key) {
                Icon(
                    Icons.Default.CheckCircle,
                    contentDescription = null,
                    modifier = Modifier.size(20.dp),
                )
            }
        },
    )
}

@Composable
private fun ItemRow(item: Item, onToggle: () -> Unit, onEdit: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .clickable(onClick = onEdit)
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier
                .size(26.dp)
                .semantics { contentDescription = "toggle" }
                .clickable(onClick = onToggle),
            contentAlignment = Alignment.Center,
        ) {
            if (item.isPurchased) {
                Icon(
                    Icons.Default.CheckCircle,
                    contentDescription = "Вернуть",
                    tint = Color(0xFF2EA043),
                    modifier = Modifier.size(26.dp),
                )
            } else {
                Box(
                    Modifier
                        .size(22.dp)
                        .border(
                            BorderStroke(2.dp, MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.5f)),
                            CircleShape,
                        ),
                )
            }
        }
        Spacer(Modifier.size(14.dp))
        Column(Modifier.weight(1f)) {
            Text(
                item.name,
                style = MaterialTheme.typography.bodyLarge,
                textDecoration = if (item.isPurchased) TextDecoration.LineThrough else null,
                color = if (item.isPurchased) MaterialTheme.colorScheme.onSurfaceVariant
                else MaterialTheme.colorScheme.onSurface,
            )
            if (item.subtitle.isNotEmpty()) {
                Text(
                    item.subtitle,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
        if (item.priceText != null) {
            Spacer(Modifier.size(8.dp))
            Text(
                item.priceText!!,
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.SemiBold,
            )
        }
    }
}
