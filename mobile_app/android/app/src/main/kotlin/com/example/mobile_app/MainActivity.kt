package com.example.mobile_app

import android.Manifest
import android.content.pm.PackageManager
import android.telephony.CellInfo
import android.telephony.CellInfoCdma
import android.telephony.CellInfoGsm
import android.telephony.CellInfoLte
import android.telephony.CellInfoNr
import android.telephony.CellInfoWcdma
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "ethionet_monitor/signal"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            if (call.method == "getCellSignal") {

                if (checkSelfPermission(
                        Manifest.permission.ACCESS_FINE_LOCATION
                    ) != PackageManager.PERMISSION_GRANTED
                ) {
                    result.error(
                        "PERMISSION_DENIED",
                        "Location permission is required.",
                        null
                    )
                    return@setMethodCallHandler
                }

                try {
                    val telephonyManager =
                        getSystemService(TELEPHONY_SERVICE) as TelephonyManager

                    val cells: List<CellInfo> =
                        telephonyManager.allCellInfo ?: emptyList()

                    val cell = cells
                        .filter { it.isRegistered }
                        .firstOrNull() ?: cells.firstOrNull()

                    if (cell == null) {
                        result.error(
                            "NO_SIGNAL",
                            "Cellular signal information is unavailable.",
                            null
                        )
                        return@setMethodCallHandler
                    }

                    val signal = when (cell) {
                        is CellInfoLte ->
                            Pair("4G/LTE", cell.cellSignalStrength.dbm)

                        is CellInfoNr ->
                            Pair("5G", cell.cellSignalStrength.dbm)

                        is CellInfoWcdma ->
                            Pair("3G/WCDMA", cell.cellSignalStrength.dbm)

                        is CellInfoGsm ->
                            Pair("2G/GSM", cell.cellSignalStrength.dbm)

                        is CellInfoCdma ->
                            Pair("CDMA", cell.cellSignalStrength.dbm)

                        else -> Pair("Unknown", Int.MAX_VALUE)
                    }

                    if (signal.second == Int.MAX_VALUE ||
                        signal.second == CellInfo.UNAVAILABLE
                    ) {
                        result.error(
                            "SIGNAL_UNAVAILABLE",
                            "The phone did not provide a valid signal reading.",
                            null
                        )
                    } else {
                        result.success(
                            mapOf(
                                "networkType" to signal.first,
                                "signalDbm" to signal.second
                            )
                        )
                    }

                } catch (e: SecurityException) {
                    result.error(
                        "PERMISSION_DENIED",
                        "Android denied access to cellular information.",
                        null
                    )
                } catch (e: Exception) {
                    result.error(
                        "SIGNAL_ERROR",
                        e.message ?: "Could not read cellular signal.",
                        null
                    )
                }

            } else {
                result.notImplemented()
            }
        }
    }
}
