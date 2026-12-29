package com.tertiary.verify.data_model.model.beans.lookup;

import javax.validation.constraints.NotNull;
import javax.validation.constraints.NotBlank;
import javax.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class FacultyRequest {
  private Long id;
  @NotBlank @Size(max = 100) private String description;
  @NotBlank @Size(max = 10) private String code;
}
