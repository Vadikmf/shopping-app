package com.vadikmf.pokupki

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExposedDropdownMenuBox
import androidx.compose.material3.ExposedDropdownMenuDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TimePicker
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/** Форма новой позиции / редактирования (зеркаляет iOS AddItemView/EditItemView). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AddEditSheet(
    initial: Item?,
    onDismiss: () -> Unit,
    onSave: (Item) -> Unit,
    onDelete: (() -> Unit)?,
    onRequestNotifPermission: () -> Unit,
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    var name by remember { mutableStateOf(initial?.name ?: "") }
    var weightText by remember {
        mutableStateOf(initial?.weight?.let { Item.formatNumber(it) } ?: "")
    }
    var qty by remember { mutableStateOf(initial?.weight?.let { maxOf(1, it.toInt()) } ?: 1) }
    var unit by remember { mutableStateOf(initial?.unit ?: UnitKind.KILOGRAM) }
    var hasWeight by remember { mutableStateOf(initial?.weight != null) }
    var category by remember { mutableStateOf(initial?.category ?: ItemCategory.NONE.raw) }
    var priceText by remember {
        mutableStateOf(initial?.price?.let { Item.formatNumber(it) } ?: "")
    }
    var hasReminder by remember { mutableStateOf(initial?.reminderAt != null) }
    var reminderMillis by remember {
        mutableLongStateOf(
            initial?.reminderAt ?: (System.currentTimeMillis() + 3_600_000L),
        )
    }

    var showDate by remember { mutableStateOf(false) }
    var showTime by remember { mutableStateOf(false) }
    var catMenu by remember { mutableStateOf(false) }

    val dateState = rememberDatePickerState(
        initialSelectedDateMillis = atUtcMidnight(reminderMillis),
    )
    val timeState = rememberTimePickerState(
        initialHour = localHour(reminderMillis),
        initialMinute = localMinute(reminderMillis),
        is24Hour = true,
    )

    fun build(): Item {
        val trimmed = name.trim()
        val newUnit = if (hasWeight) unit else null
        val newWeight = when {
            !hasWeight -> null
            unit.isCount -> qty.toDouble()
            else -> Item.parseNumber(weightText)
        }
        return Item(
            id = initial?.id ?: ItemStore.newId(),
            name = trimmed,
            weight = newWeight,
            unit = newUnit,
            price = Item.parseNumber(priceText),
            category = category,
            isPurchased = initial?.isPurchased ?: false,
            createdAt = initial?.createdAt ?: System.currentTimeMillis(),
            purchasedAt = initial?.purchasedAt,
            reminderAt = if (hasReminder) reminderMillis else null,
        )
    }

    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = sheetState) {
        Column(
            Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .imePadding()
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
        ) {
            Text(
                if (initial == null) "Новая позиция" else "Редактирование",
                style = MaterialTheme.typography.titleLarge,
                fontWeight = FontWeight.Bold,
            )
            Spacer(Modifier.height(16.dp))

            SectionLabel("Наименование")
            OutlinedTextField(
                value = name,
                onValueChange = { name = it },
                placeholder = { Text("Например: Молоко") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
            )
            Spacer(Modifier.height(14.dp))

            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    SectionLabel("Вес / количество — необязательно")
                    Text(
                        "Указать вес / количество",
                        style = MaterialTheme.typography.bodyLarge,
                    )
                }
                Switch(checked = hasWeight, onCheckedChange = { hasWeight = it })
            }
            if (hasWeight) {
                Spacer(Modifier.height(8.dp))
                if (unit.isCount) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Количество", style = MaterialTheme.typography.bodyLarge)
                        Spacer(Modifier.size(14.dp))
                        OutlinedButton(
                            onClick = { if (qty > 1) qty -= 1 },
                            enabled = qty > 1,
                        ) { Text("−") }
                        Text(
                            "$qty",
                            style = MaterialTheme.typography.bodyLarge,
                            modifier = Modifier.padding(horizontal = 16.dp),
                        )
                        OutlinedButton(onClick = { qty += 1 }) { Text("+") }
                    }
                } else {
                    OutlinedTextField(
                        value = weightText,
                        onValueChange = { v ->
                            if (v.matches("[0-9.,\\s]*".toRegex())) weightText = v
                        },
                        placeholder = { Text("Например: 1,2") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    UnitKind.entries.forEach { u ->
                        FilterChip(
                            selected = unit == u,
                            onClick = { unit = u },
                            label = { Text(u.raw) },
                        )
                    }
                }
            }
            Spacer(Modifier.height(14.dp))

            SectionLabel("Категория — необязательно")
            ExposedDropdownMenuBox(expanded = catMenu, onExpandedChange = { catMenu = it }) {
                OutlinedTextField(
                    value = ItemCategory.from(category).title,
                    onValueChange = { },
                    readOnly = true,
                    singleLine = true,
                    trailingIcon = {
                        Icon(Icons.Default.ArrowDropDown, contentDescription = null)
                    },
                    modifier = Modifier
                        .fillMaxWidth()
                        .menuAnchor(),
                )
                androidx.compose.material3.DropdownMenu(
                    expanded = catMenu,
                    onDismissRequest = { catMenu = false },
                ) {
                    ItemCategory.entries.forEach { c ->
                        androidx.compose.material3.DropdownMenuItem(
                            text = { Text(c.title) },
                            onClick = {
                                category = c.raw
                                catMenu = false
                            },
                        )
                    }
                }
            }
            Spacer(Modifier.height(14.dp))

            SectionLabel("Цена — необязательно")
            OutlinedTextField(
                value = priceText,
                onValueChange = { v ->
                    if (v.matches("[0-9.,\\s]*".toRegex())) priceText = v
                },
                placeholder = { Text("Например: 89") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                modifier = Modifier.fillMaxWidth(),
            )
            Spacer(Modifier.height(14.dp))

            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Напомнить", style = MaterialTheme.typography.bodyLarge)
                Spacer(Modifier.size(12.dp))
                Switch(
                    checked = hasReminder,
                    onCheckedChange = { on ->
                        hasReminder = on
                        if (on) onRequestNotifPermission()
                    },
                )
            }
            if (hasReminder) {
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(onClick = { showDate = true }) {
                        Text(SIMPLE_DATE.format(Date(reminderMillis)))
                    }
                    OutlinedButton(onClick = { showTime = true }) {
                        Text(SIMPLE_TIME.format(Date(reminderMillis)))
                    }
                }
            }

            if (onDelete != null) {
                Spacer(Modifier.height(20.dp))
                TextButton(
                    onClick = onDelete,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text("Удалить позицию", color = Color(0xFFD32F2F))
                }
            }

            Spacer(Modifier.height(20.dp))
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(12.dp, Alignment.End),
            ) {
                OutlinedButton(onClick = onDismiss) { Text("Отмена") }
                Button(
                    onClick = { onSave(build()) },
                    enabled = name.trim().isNotEmpty(),
                ) {
                    Text(if (initial == null) "Добавить" else "Сохранить")
                }
            }
        }
    }

    if (showDate) {
        DatePickerDialog(
            onDismissRequest = { showDate = false },
            confirmButton = {
                TextButton(
                    enabled = dateState.selectedDateMillis != null,
                    onClick = {
                        dateState.selectedDateMillis?.let { sel ->
                            reminderMillis = combine(sel, timeState.hour, timeState.minute)
                        }
                        showDate = false
                    },
                ) { Text("ОК") }
            },
            dismissButton = {
                TextButton(onClick = { showDate = false }) { Text("Отмена") }
            },
        ) { DatePicker(state = dateState) }
    }

    if (showTime) {
        AlertDialog(
            onDismissRequest = { showTime = false },
            confirmButton = {
                TextButton(
                    onClick = {
                        reminderMillis = combine(
                            atUtcMidnight(reminderMillis),
                            timeState.hour,
                            timeState.minute,
                        )
                        showTime = false
                    },
                ) { Text("ОК") }
            },
            dismissButton = {
                TextButton(onClick = { showTime = false }) { Text("Отмена") }
            },
            text = { TimePicker(state = timeState) },
        )
    }
}

@Composable
private fun SectionLabel(text: String) {
    Text(
        text.uppercase(Locale.getDefault()),
        style = MaterialTheme.typography.labelMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier.padding(bottom = 6.dp),
    )
}

private val SIMPLE_DATE = SimpleDateFormat("d MMMM", Locale("ru"))
private val SIMPLE_TIME = SimpleDateFormat("HH:mm", Locale("ru"))

private fun atUtcMidnight(millis: Long): Long {
    val c = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
    c.timeInMillis = millis
    c.set(Calendar.HOUR_OF_DAY, 0)
    c.set(Calendar.MINUTE, 0)
    c.set(Calendar.SECOND, 0)
    c.set(Calendar.MILLISECOND, 0)
    return c.timeInMillis
}

private fun localHour(millis: Long): Int =
    Calendar.getInstance().let { it.timeInMillis = millis; it.get(Calendar.HOUR_OF_DAY) }

private fun localMinute(millis: Long): Int =
    Calendar.getInstance().let { it.timeInMillis = millis; it.get(Calendar.MINUTE) }

/** Дата из DatePicker (UTC midnight) + время -> локальный момент. */
private fun combine(utcMidnightMillis: Long, hour: Int, minute: Int): Long {
    val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
    utc.timeInMillis = utcMidnightMillis
    val local = Calendar.getInstance()
    local.set(
        utc.get(Calendar.YEAR),
        utc.get(Calendar.MONTH),
        utc.get(Calendar.DAY_OF_MONTH),
        hour, minute, 0,
    )
    local.set(Calendar.MILLISECOND, 0)
    return local.timeInMillis
}
