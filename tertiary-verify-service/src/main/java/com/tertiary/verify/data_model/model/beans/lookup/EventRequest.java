package com.tertiary.verify.data_model.model.beans.lookup;

import javax.persistence.*;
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
public class EventRequest {

  private Long id;
  @NotBlank @Size(max = 10) private String code;
  @NotBlank @Size(max = 500) private String title;
  @NotBlank @Size(max = 500) private String subTitle;
  @NotNull @Size(max = 500) private String imageUrl;
  @NotBlank private String description;
  @NotBlank private String dateAndTime;
  @NotNull private Boolean active;
  @NotBlank @Size(max = 500) private String location;
}
