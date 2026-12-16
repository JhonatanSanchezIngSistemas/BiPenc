import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:bipenc/datos/modelos/sunat/comprobante_electronico.dart';

/// Constructor de documentos electronicos en formato estandar XML UBL 2.1 SUNAT.
abstract final class GeneradorUbl21 {
  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _timeFormat = DateFormat('HH:mm:ss');

  /// Genera el contenido XML completo de un Invoice UBL 2.1.
  static String generarXml(ComprobanteElectronico c) {
    final sb = StringBuffer();
    sb.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    sb.writeln(
        '<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2"');
    sb.writeln(
        ' xmlns:cac="urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2"');
    sb.writeln(
        ' xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2"');
    sb.writeln(' xmlns:ds="http://www.w3.org/2000/09/xmldsig#">');

    _appendMetadata(sb, c);
    _appendSupplier(sb, c.emisor);
    _appendCustomer(sb, c.cliente);
    _appendTaxTotals(sb, c);
    _appendMonetaryTotals(sb, c);

    for (final item in c.items) {
      _appendInvoiceLine(sb, item, c.moneda);
    }

    sb.writeln('</Invoice>');
    return sb.toString();
  }

  /// Calcula el DigestValue en base64 (SHA-256) del documento XML.
  static String calcularDigest(String xmlContent) {
    final bytes = utf8.encode(xmlContent);
    final digest = sha256.convert(bytes);
    return base64.encode(digest.bytes);
  }

  static void _appendMetadata(StringBuffer sb, ComprobanteElectronico c) {
    sb.writeln('  <cbc:UBLVersionID>2.1</cbc:UBLVersionID>');
    sb.writeln('  <cbc:CustomizationID>2.0</cbc:CustomizationID>');
    sb.writeln('  <cbc:ID>${c.idCompleto}</cbc:ID>');
    sb.writeln(
        '  <cbc:IssueDate>${_dateFormat.format(c.fechaEmision)}</cbc:IssueDate>');
    sb.writeln(
        '  <cbc:IssueTime>${_timeFormat.format(c.fechaEmision)}</cbc:IssueTime>');
    sb.writeln(
        '  <cbc:InvoiceTypeCode listID="0101">${c.tipoComprobante.codigo}</cbc:InvoiceTypeCode>');
    sb.writeln(
        '  <cbc:DocumentCurrencyCode>${c.moneda}</cbc:DocumentCurrencyCode>');
  }

  static void _appendSupplier(StringBuffer sb, EmisorSunat emisor) {
    sb.writeln('  <cac:AccountingSupplierParty>');
    sb.writeln('    <cac:Party>');
    sb.writeln('      <cac:PartyIdentification>');
    sb.writeln('        <cbc:ID schemeID="6">${emisor.ruc}</cbc:ID>');
    sb.writeln('      </cac:PartyIdentification>');
    sb.writeln('      <cac:PartyLegalEntity>');
    sb.writeln(
        '        <cbc:RegistrationName><![CDATA[${emisor.razonSocial}]]></cbc:RegistrationName>');
    sb.writeln('      </cac:PartyLegalEntity>');
    sb.writeln('    </cac:Party>');
    sb.writeln('  </cac:AccountingSupplierParty>');
  }

  static void _appendCustomer(StringBuffer sb, ClienteSunat cliente) {
    sb.writeln('  <cac:AccountingCustomerParty>');
    sb.writeln('    <cac:Party>');
    sb.writeln('      <cac:PartyIdentification>');
    sb.writeln(
        '        <cbc:ID schemeID="${cliente.tipoDocumento.codigo}">${cliente.numeroDocumento}</cbc:ID>');
    sb.writeln('      </cac:PartyIdentification>');
    sb.writeln('      <cac:PartyLegalEntity>');
    sb.writeln(
        '        <cbc:RegistrationName><![CDATA[${cliente.razonSocial}]]></cbc:RegistrationName>');
    sb.writeln('      </cac:PartyLegalEntity>');
    sb.writeln('    </cac:Party>');
    sb.writeln('  </cac:AccountingCustomerParty>');
  }

  static void _appendTaxTotals(StringBuffer sb, ComprobanteElectronico c) {
    sb.writeln('  <cac:TaxTotal>');
    sb.writeln(
        '    <cbc:TaxAmount currencyID="${c.moneda}">${c.igv.toStringAsFixed(2)}</cbc:TaxAmount>');
    sb.writeln('    <cac:TaxSubtotal>');
    sb.writeln(
        '      <cbc:TaxableAmount currencyID="${c.moneda}">${c.operacionGravada.toStringAsFixed(2)}</cbc:TaxableAmount>');
    sb.writeln(
        '      <cbc:TaxAmount currencyID="${c.moneda}">${c.igv.toStringAsFixed(2)}</cbc:TaxAmount>');
    sb.writeln('      <cac:TaxCategory>');
    sb.writeln('        <cac:TaxScheme>');
    sb.writeln('          <cbc:ID>1000</cbc:ID>');
    sb.writeln('          <cbc:Name>IGV</cbc:Name>');
    sb.writeln('          <cbc:TaxTypeCode>VAT</cbc:TaxTypeCode>');
    sb.writeln('        </cac:TaxScheme>');
    sb.writeln('      </cac:TaxCategory>');
    sb.writeln('    </cac:TaxSubtotal>');
    sb.writeln('  </cac:TaxTotal>');
  }

  static void _appendMonetaryTotals(StringBuffer sb, ComprobanteElectronico c) {
    sb.writeln('  <cac:LegalMonetaryTotal>');
    sb.writeln(
        '    <cbc:LineExtensionAmount currencyID="${c.moneda}">${c.operacionGravada.toStringAsFixed(2)}</cbc:LineExtensionAmount>');
    sb.writeln(
        '    <cbc:TaxInclusiveAmount currencyID="${c.moneda}">${c.total.toStringAsFixed(2)}</cbc:TaxInclusiveAmount>');
    sb.writeln(
        '    <cbc:PayableAmount currencyID="${c.moneda}">${c.total.toStringAsFixed(2)}</cbc:PayableAmount>');
    sb.writeln('  </cac:LegalMonetaryTotal>');
  }

  static void _appendInvoiceLine(
      StringBuffer sb, ItemComprobanteSunat item, String moneda) {
    sb.writeln('  <cac:InvoiceLine>');
    sb.writeln('    <cbc:ID>${item.numeroItem}</cbc:ID>');
    sb.writeln(
        '    <cbc:InvoicedQuantity unitCode="${item.unidadMedida}">${item.cantidad}</cbc:InvoicedQuantity>');
    sb.writeln(
        '    <cbc:LineExtensionAmount currencyID="$moneda">${item.valorUnitario.toStringAsFixed(2)}</cbc:LineExtensionAmount>');
    sb.writeln('    <cac:PricingReference>');
    sb.writeln('      <cac:AlternativeConditionPrice>');
    sb.writeln(
        '        <cbc:PriceAmount currencyID="$moneda">${item.precioUnitario.toStringAsFixed(2)}</cbc:PriceAmount>');
    sb.writeln('        <cbc:PriceTypeCode>01</cbc:PriceTypeCode>');
    sb.writeln('      </cac:AlternativeConditionPrice>');
    sb.writeln('    </cac:PricingReference>');
    sb.writeln('    <cac:Item>');
    sb.writeln(
        '      <cbc:Description><![CDATA[${item.descripcion}]]></cbc:Description>');
    sb.writeln('    </cac:Item>');
    sb.writeln('    <cac:Price>');
    sb.writeln(
        '      <cbc:PriceAmount currencyID="$moneda">${item.valorUnitario.toStringAsFixed(2)}</cbc:PriceAmount>');
    sb.writeln('    </cac:Price>');
    sb.writeln('  </cac:InvoiceLine>');
  }
}
