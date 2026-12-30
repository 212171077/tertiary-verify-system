package com.tertiary.verify.service;

import com.tertiary.verify.data_model.model.beans.InstitutionAddressRequest;
import com.tertiary.verify.data_model.model.beans.MessageResponse;
import com.tertiary.verify.data_model.model.entities.Address;
import com.tertiary.verify.data_model.model.entities.InstCourseAddress;
import com.tertiary.verify.data_model.model.entities.Institution;
import com.tertiary.verify.data_model.model.entities.enums.ApprovalStatusEnum;
import com.tertiary.verify.data_model.model.entities.lookup.City;
import com.tertiary.verify.data_model.model.entities.lookup.Province;
import com.tertiary.verify.data_model.model.repositories.AddressRepository;
import com.tertiary.verify.framework.AbstractService;
import com.tertiary.verify.service.lookup.CityService;
import com.tertiary.verify.service.lookup.ProvinceService;
import java.util.*;
import javax.validation.constraints.NotNull;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AddressService extends AbstractService {
  @Autowired AddressRepository repository;
  @Autowired InstitutionService institutionService;
  @Autowired CityService cityService;

  @Autowired ProvinceService provinceService;

  @Autowired InstCourseAddressService instCourseAddressService;

  @CacheEvict(value = "addresses", allEntries = true)
  public void saveAddress(Address address) {
    if (address.getId() == null) {
      address.setCreateDate(new Date());
    } else {
      address.setLastUpdateDate(new Date());
    }
    repository.save(address);
  }

  @Transactional
  @CacheEvict(value = {"addresses", "institutions", "institution_course", "inst_course_addresses"}, allEntries = true)
  public ResponseEntity<MessageResponse> saveAddress(InstitutionAddressRequest request) {
    Institution institution = institutionService.lockInstitution(request.getInstitutionId());
    if (institution == null || Boolean.TRUE.equals(institution.getDeleted())) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "Invalid institution ID", null));
    }

    Address address = request.getId() == null ? new Address() : findById(request.getId());
    if (address == null || (request.getId() != null && (address.getInstitution() == null
        || !Objects.equals(address.getInstitution().getId(), institution.getId())))) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "Invalid address for this institution", null));
    }

    City city;
    Province province;
    try {
      city = cityService.findByName(request.getCity());
      province = provinceService.findByName(request.getProvince());
    } catch (Exception e) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "Invalid city or province", null));
    }
    if (city == null || province == null || city.getProvince() == null
        || !Objects.equals(city.getProvince().getId(), province.getId())) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "City does not belong to the selected province", null));
    }

    // Validate relationship and lookups before changing any managed entities.
    address.setAddressLine1(request.getAddressLine1());
    address.setAddressLine2(request.getAddressLine2());
    address.setAddressLine3(request.getAddressLine3());
    address.setAddressLine4(request.getAddressLine4());
    address.setCity(city);
    address.setProvince(province);
    address.setCode(request.getCode());
    address.setInstitution(institution);
    address.setExaminationNumber(request.getExaminationNumber());
    saveAddress(address);
    institutionService.markEditedByCurrentActor(institution);
    institutionService.saveInstitution(institution);
    Map<String, Long> data = new HashMap<>();
    data.put("addressId", address.getId());
    return ResponseEntity.ok().body(new MessageResponse(true, "Institution address updated", data));
  }

  @CacheEvict(value = "addresses", allEntries = true)
  public void deleteAddress(Address address) {
    repository.delete(address);
  }

  @Transactional
  @CacheEvict(value = {"addresses", "institutions", "institution_course", "inst_course_addresses"}, allEntries = true)
  public ResponseEntity<?> deleteAddressByID(Long id) {
    Address address = repository.findById(id);
    // Do not let the institution endpoint delete a reporter's or user's address.
    if (address == null || address.getInstitution() == null) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "Address not found", null));
    }
    Institution institution = institutionService.lockInstitution(address.getInstitution().getId());
    if (institution == null || Boolean.TRUE.equals(institution.getDeleted())) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "Invalid institution ID", null));
    }
    List<InstCourseAddress> courseAddressList = instCourseAddressService.findByAddress(address);
    if (courseAddressList != null && !courseAddressList.isEmpty()) {
      return ResponseEntity.unprocessableEntity()
          .body(new MessageResponse(false, "Address is linked to an institution course", null));
    }
    deleteAddress(address);
    institutionService.markEditedByCurrentActor(institution);
    institutionService.saveInstitution(institution);
    return ResponseEntity.ok().body(new MessageResponse(true, "Address deleted", null));
  }

  public List<Address> findByIds(@NotNull List<Long> idList) {
    return repository.findByIds(idList);
  }

  public Address findById(Long parseLong) {
    if (parseLong != null) {
      return repository.findById(parseLong);
    } else {
      return null;
    }
  }

  public long countByCity(City city) {
    return repository.countByCity(city);
  }

  public long countByProvince(Province province) {
    return repository.countByProvince(province);
  }
}
