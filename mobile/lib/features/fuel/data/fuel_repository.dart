import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';

const _uuid = Uuid();

class FuelRepository {
  final ApiClient _client;
  final AppDatabase? _db;
  final void Function(bool)? _setOffline;

  FuelRepository(
    this._client, {
    AppDatabase? db,
    void Function(bool)? setOffline,
  })  : _db = db,
        _setOffline = setOffline;

  Future<VehicleOut> getVehicle() async {
    const cacheKey = 'fuel_vehicle';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(ApiPaths.vehicle);
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return VehicleOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return VehicleOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<VehicleOut> updateVehicle(VehicleUpdate payload) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        ApiPaths.vehicle,
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot('fuel_vehicle', res.data!);
      return VehicleOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<FuelLogListOut> listFuelLogs({
    String? from,
    String? to,
    String? vehicleId,
    int limit = 100,
    int offset = 0,
  }) async {
    final cacheKey = 'fuel_logs_${from ?? ''}_${to ?? ''}_${vehicleId ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.fuelLogs,
        queryParameters: {
          'from': ?from,
          'to': ?to,
          'vehicle_id': ?vehicleId,
          'limit': limit,
          'offset': offset,
        },
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return FuelLogListOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return FuelLogListOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<FuelLogOut> createFuelLog(FuelLogCreate payload) async {
    final cid = payload.clientId ?? _uuid.v4();
    final withCid = FuelLogCreate(
      vehicleId: payload.vehicleId,
      logDate: payload.logDate,
      odometerKm: payload.odometerKm,
      litres: payload.litres,
      pricePerLitrePaise: payload.pricePerLitrePaise,
      amountPaise: payload.amountPaise,
      isFullTank: payload.isFullTank,
      odometerReset: payload.odometerReset,
      spendEntryId: payload.spendEntryId,
      note: payload.note,
      pump: payload.pump,
      clientId: cid,
    );

    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.fuelLogs,
        data: withCid.toJson(),
      );
      _setOffline?.call(false);
      return FuelLogOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueCreate(
          entityType: 'fuel_log',
          clientId: cid,
          payload: withCid.toJson(),
        );
        final now = DateTime.now().toUtc().toIso8601String();
        return FuelLogOut(
          id: 'offline-$cid',
          vehicleId: withCid.vehicleId ?? '',
          logDate: withCid.logDate ?? IstDateHelper.todayIstString(),
          odometerKm: withCid.odometerKm,
          litres: withCid.litres,
          pricePerLitrePaise: withCid.pricePerLitrePaise,
          amountPaise: withCid.amountPaise,
          isFullTank: withCid.isFullTank ?? true,
          odometerReset: withCid.odometerReset ?? false,
          mileageConfirmed: false,
          note: withCid.note,
          pump: withCid.pump,
          clientId: cid,
          createdAt: now,
          updatedAt: now,
          warnings: const ['Pending sync'],
        );
      }
      throw apiErr;
    }
  }

  Future<FuelLogOut> updateFuelLog(
    String id,
    FuelLogUpdate payload, {
    String? clientId,
  }) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueUpdate(
        entityType: 'fuel_log',
        clientId: cid,
        payload: payload.toJson(),
      );
      final now = DateTime.now().toUtc().toIso8601String();
      return FuelLogOut(
        id: id,
        vehicleId: '',
        logDate: payload.logDate ?? IstDateHelper.todayIstString(),
        odometerKm: payload.odometerKm ?? '0.0',
        litres: payload.litres ?? '0.00',
        pricePerLitrePaise: payload.pricePerLitrePaise ?? 0,
        amountPaise: payload.amountPaise ?? 0,
        isFullTank: payload.isFullTank ?? true,
        odometerReset: payload.odometerReset ?? false,
        mileageConfirmed: payload.mileageConfirmed ?? false,
        note: payload.note,
        pump: payload.pump,
        clientId: cid,
        createdAt: now,
        updatedAt: now,
      );
    }

    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.fuelLogs}/$id',
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      return FuelLogOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueUpdate(
          entityType: 'fuel_log',
          clientId: clientId ?? id,
          serverId: id,
          payload: payload.toJson(),
        );
        final now = DateTime.now().toUtc().toIso8601String();
        return FuelLogOut(
          id: id,
          vehicleId: '',
          logDate: payload.logDate ?? IstDateHelper.todayIstString(),
          odometerKm: payload.odometerKm ?? '0.0',
          litres: payload.litres ?? '0.00',
          pricePerLitrePaise: payload.pricePerLitrePaise ?? 0,
          amountPaise: payload.amountPaise ?? 0,
          isFullTank: payload.isFullTank ?? true,
          odometerReset: payload.odometerReset ?? false,
          mileageConfirmed: payload.mileageConfirmed ?? false,
          note: payload.note,
          pump: payload.pump,
          clientId: clientId ?? id,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  Future<FuelLogOut> confirmFuelLog(String id) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.fuelLogs}/$id/confirm',
      );
      _setOffline?.call(false);
      return FuelLogOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteFuelLog(String id, {String? clientId}) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueDelete(entityType: 'fuel_log', clientId: cid);
      return;
    }

    try {
      await _client.dio.delete<void>('${ApiPaths.fuelLogs}/$id');
      _setOffline?.call(false);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueDelete(
          entityType: 'fuel_log',
          clientId: clientId ?? id,
          serverId: id,
        );
        return;
      }
      throw apiErr;
    }
  }

  Future<FuelLogOut> restoreFuelLog(String id) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.fuelLogs}/$id/restore',
      );
      _setOffline?.call(false);
      return FuelLogOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<UnlinkedPetrolSpendListOut> listUnlinkedPetrolSpends() async {
    const cacheKey = 'fuel_unlinked';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(ApiPaths.fuelUnlinked);
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return UnlinkedPetrolSpendListOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return UnlinkedPetrolSpendListOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<void> dismissUnlinkedPetrolSpend(String spendId) async {
    try {
      await _client.dio.post<void>('${ApiPaths.spends}/$spendId/dismiss-fuel');
      _setOffline?.call(false);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<FuelSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
    String? vehicleId,
  }) async {
    final cacheKey = 'fuel_summary_${period}_${date ?? ''}_${from ?? ''}_${to ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.fuelSummary,
        queryParameters: {
          'period': period,
          'date': ?date,
          'from': ?from,
          'to': ?to,
          'vehicle_id': ?vehicleId,
        },
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return FuelSummaryOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return FuelSummaryOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<FuelMileageSeriesOut> getMileageSeries({
    required String period,
    String? date,
    String? vehicleId,
  }) async {
    final cacheKey = 'fuel_mileage_${period}_${date ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.fuelMileage,
        queryParameters: {
          'period': period,
          'date': ?date,
          'vehicle_id': ?vehicleId,
        },
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return FuelMileageSeriesOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return FuelMileageSeriesOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<FuelEstimateOut> getEstimate({String? vehicleId}) async {
    const cacheKey = 'fuel_estimate';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.fuelEstimate,
        queryParameters: {'vehicle_id': ?vehicleId},
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return FuelEstimateOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return FuelEstimateOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<OdometerReadingOut> createOdometerReading(OdometerReadingCreate payload) async {
    final cid = payload.clientId ?? _uuid.v4();
    final withCid = OdometerReadingCreate(
      vehicleId: payload.vehicleId,
      readingDate: payload.readingDate,
      odometerKm: payload.odometerKm,
      clientId: cid,
    );
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.odometerReadings,
        data: withCid.toJson(),
      );
      _setOffline?.call(false);
      return OdometerReadingOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueCreate(
          entityType: 'odometer_reading',
          clientId: cid,
          payload: withCid.toJson(),
        );
        final now = DateTime.now().toUtc().toIso8601String();
        return OdometerReadingOut(
          id: 'offline-$cid',
          vehicleId: withCid.vehicleId ?? '',
          readingDate: withCid.readingDate ?? IstDateHelper.todayIstString(),
          odometerKm: withCid.odometerKm,
          clientId: cid,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  static String buildFuelCsv(List<FuelLogOut> logs) {
    final buf = StringBuffer();
    buf.writeln('Date,OdometerKm,Litres,PricePerLitreINR,AmountINR,FullTank,MileageKmPerL,CostPerKmINR,Pump,Note');
    for (final log in logs) {
      final note = (log.note ?? '').replaceAll('"', '""');
      final pump = (log.pump ?? '').replaceAll('"', '""');
      buf.writeln(
        '${log.logDate},${log.odometerKm},${log.litres},'
        '${MoneyFormatter.paiseToApiString(log.pricePerLitrePaise)},'
        '${MoneyFormatter.paiseToApiString(log.amountPaise)},'
        '${log.isFullTank ? 'Yes' : 'No'},'
        '${log.mileageKmPerL ?? ''},'
        '${log.costPerKmPaise != null ? MoneyFormatter.paiseToApiString(log.costPerKmPaise!) : ''},'
        '"$pump","$note"',
      );
    }
    return buf.toString();
  }
}
